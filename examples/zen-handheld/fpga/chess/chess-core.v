// chess_core.v - the rules of "Chess" in hardware plus the computer opponent (engine v3)
// Rules: all legal moves (castling, en passant, promotion), check, checkmate, stalemate, the 50-move and too-little-material draws.
// Controls: the D-pad moves a cursor over the board, A picks up the piece under the cursor; while a piece is held the cursor only
// visits that piece's legal squares (the D-pad jumps to the nearest one in its direction) and A plays the move (a pawn reaching the
// last rank becomes a queen); B puts the piece back. On the first screen the D-pad or B
// switches the mode and A starts. One clock does one small step.
// Engine v3 (reference model: model/engine3.py, same move order and same scores at a fixed depth):
//   - alpha-beta search (fail-soft negamax) with iterative deepening under a clock budget (BUDGET clocks per move)
//   - PeSTO evaluation: tapered middle-game / endgame tables (chess_pst.v), material, tables and game phase kept move by move
//   - 24-bit Zobrist hash (keys from two small constant tables and an adder, no key ROM) and a 512-entry transposition table (chess_tt.v):
//     hash move first, cutoffs from stored bounds; cleared at the start of every computer move
//   - move order of a node: hash move, captures and promotions, the two killer moves of the ply (chess_kram.v), the other quiet moves
//   - null-move pruning (R = 2, 3 from depth 6) and late-move reductions (quiet moves after the first three, depth 3 or more)
//   - quiescence search past the depth limit (captures only, stand pat, delta pruning), and a check extension
//   - the generator jumps to the next own piece in one clock, and skips candidates that do not belong to the pass without playing them
//   - fast legality test: a candidate that is not a king move, not en passant and is made while not in check only needs the one ray
//     from the own king through its origin square looked at (most candidates need no scan at all)
//   - opening book handshake: when the computer is to move it first waits up to BOOK_WAIT clocks for a book move from the RP2350
// The search works on one board (W) with make / unmake; every ply's undo data, alpha, beta and generator state go on a stack in
// block RAM (chess_stack.v). The game position (G) is a separate copy, so the display never shows positions under search.
`default_nettype none

module chess_core #(
    parameter FIXED_DEPTH = 0,          // 0: iterative deepening until BUDGET; n > 0: always search exactly n plies (tests)
    parameter BUDGET = 40625000,        // clocks per computer move (2 s at 20.3125 MHz)
    parameter MAX_DEPTH = 10,           // deepest iteration
    parameter BOOK_WAIT = 4062500       // clocks the computer waits for a book move (0.2 s)
) (
    input  wire         clk,        // fabric clock
    input  wire         rst,        // synchronous reset, starts a new game
    input  wire         restart,    // one-clock pulse: new game
    input  wire         ev_tick,    // one-clock pulse: look at the buttons
    input  wire         k_a,        // button A held: pick up / play
    input  wire         k_b,        // button B held: put back
    input  wire         k_u,        // D-pad up held
    input  wire         k_d,        // D-pad down held
    input  wire         k_l,        // D-pad left held
    input  wire         k_r,        // D-pad right held
    input  wire [7:0]   bk_tag,     // book answer: the game ply it is for (written last by the RP2350)
    input  wire         bk_ok,      // book answer: 1 = a book move, 0 = no book move for this position
    input  wire [13:0]  bk_mv,      // book answer: {from[5:0], to[5:0], promo[1:0]}
    output wire         bk_req,     // 1 while the computer waits for a book answer
    output wire [7:0]   ply_o,      // game ply (half-moves played)
    output wire         busy,       // 1 while a tick is being worked out
    output wire         over,       // game over (mate or draw)
    output wire         hold_p,     // one-clock pulse: ask for a pause (not used by this game)
    output wire [40*8-1:0] state_o  // state bytes, same layout as pack() of the model
);
    // Search limits (same as model/engine3.py)
    localparam MAX_PLY = 16;                        // stack plies
    localparam Q_PLIES = 6;                         // quiescence plies
    localparam EXT_PLY = MAX_PLY - Q_PLIES - 1;     // check extension only below this ply
    localparam signed [15:0] MATE = 16'sd30000;     // mate score
    localparam signed [15:0] MATE_B = 16'sd29900;   // scores past this are mates
    localparam signed [15:0] INF  = 16'sd32000;     // larger than any score
    localparam signed [15:0] NINF = -16'sd32000;    // smaller than any score
    localparam [4:0] LMR_DEPTH = 5'd3;              // late-move reductions from this depth
    localparam [3:0] LMR_MOVES = 4'd3;              // after this many moves searched at the node
    localparam [4:0] NULL_DEPTH = 5'd3;             // null move from this depth
    localparam [5:0] NULL_PHASE = 6'd5;             // null move only with at least this game phase on the board
    localparam signed [15:0] DELTA_M = 16'sd200;    // quiescence: captures that cannot bring the score within this of alpha are skipped

    // States: top level
    localparam [6:0] S_START = 7'd0,  S_IDLE = 7'd1,  S_EV = 7'd2,    S_BT0 = 7'd3,   S_BT1 = 7'd4,   S_BT2 = 7'd5,   S_IM = 7'd6;
    // States: apply a move to the game
    localparam [6:0] S_APMK  = 7'd7,  S_APC  = 7'd8;
    // States: write a move square by square
    localparam [6:0] K_0 = 7'd9, K_0B = 7'd10, K_1 = 7'd11, K_2 = 7'd12, K_3 = 7'd13, K_4 = 7'd14, K_5 = 7'd15, K_J = 7'd16, K_V = 7'd17;
    // States: move generator
    localparam [6:0] G_SQ    = 7'd18, G_ADDR = 7'd19, G_EVAL = 7'd20, G_EVAL2 = 7'd21, G_C0 = 7'd22, G_C1 = 7'd23, G_C2 = 7'd24;
    localparam [6:0] G_MK    = 7'd25, G_JUDGE = 7'd26, G_ADV = 7'd27, G_LEG = 7'd28, G_END = 7'd29, G_FIN = 7'd30, G_RD = 7'd31;
    // States: attack scan
    localparam [6:0] A_INIT  = 7'd32, A_ADDR = 7'd33, A_EVAL = 7'd34, A_DONE = 7'd35;
    // States: undo a move (make / unmake)
    localparam [6:0] U_0 = 7'd36, U_1 = 7'd37, U_2 = 7'd38, U_3 = 7'd39, U_4 = 7'd40;
    // States: table and hash update of a played candidate
    localparam [6:0] P_1 = 7'd41, P_2 = 7'd42, P_3 = 7'd43, P_4 = 7'd44, P_5 = 7'd45, P_6 = 7'd46, P_7 = 7'd47, P_8 = 7'd48,
                     P_9 = 7'd49, P_10 = 7'd50;
    // States: search
    localparam [6:0] S_SRCH = 7'd51, S_CLR = 7'd52, S_RCHK = 7'd53, S_EV0 = 7'd54, S_EV1 = 7'd55, S_EV2 = 7'd56, S_ITST = 7'd57,
                     S_DESC = 7'd58, S_NENT = 7'd59, S_NCHK = 7'd60, S_QENT = 7'd61, S_QW = 7'd62, S_QST = 7'd63, S_RET = 7'd64,
                     S_POP = 7'd65, S_PAR = 7'd66, S_ITEND = 7'd67, S_ABORT = 7'd68, S_DONE = 7'd69, S_NULL = 7'd70, S_MOVES = 7'd71,
                     S_P0 = 7'd72, S_EV3 = 7'd73, S_EV4 = 7'd74, S_BOOK = 7'd75, S_QCHK = 7'd76, G_SQ1 = 7'd77;
    // What the generator does with every legal move: search node, first legal move (turn start), a move of the cursor piece, the chosen
    // move, the nearest target in a D-pad direction, the book move
    localparam [2:0] GM_NODE = 3'd0, GM_FIRST = 3'd1, GM_FSEL = 3'd4, GM_FIND = 3'd5, GM_NEXTT = 3'd6, GM_BOOK = 3'd7;
    // Phases of the cursor
    localparam [1:0] PH_PIECE = 2'd0, PH_DEST = 2'd1, PH_MODE = 2'd3;
    // Game status
    localparam [2:0] ST_NORMAL = 3'd0, ST_CHECK = 3'd1, ST_MATED = 3'd2, ST_STALE = 3'd3, ST_D50 = 3'd4, ST_DMAT = 3'd5;
    // Start position: square 0 (a1) in the low nibble
    localparam [255:0] START_BD = 256'hcabedbac99999999000000000000000000000000000000001111111142365324;

    // ---- Zobrist key of a 10-bit index {colour, type[2:0], square[5:0]}: ZR1[colour, type] + ZR2[square] (mod 2^24), as zk() of
    // model/engine3.py. Castling rights c: index c; en passant file f: 32 + f; black to move: 48. Constants: random.Random(99).
    // Key part of {colour, type}
    function [23:0] zr1(input [3:0] i);
        case (i)
            4'd0: zr1 = 24'h676B1B;
            4'd1: zr1 = 24'h617901;
            4'd2: zr1 = 24'h333824;
            4'd3: zr1 = 24'h9974D7;
            4'd4: zr1 = 24'h2DC5FD;
            4'd5: zr1 = 24'h3AF27F;
            4'd6: zr1 = 24'h3F9931;
            4'd7: zr1 = 24'h221C4E;
            4'd8: zr1 = 24'hC28753;
            4'd9: zr1 = 24'h162A01;
            4'd10: zr1 = 24'h404B6E;
            4'd11: zr1 = 24'hBAA1C6;
            4'd12: zr1 = 24'h6210B7;
            4'd13: zr1 = 24'h87E355;
            4'd14: zr1 = 24'hAF2ED9;
            4'd15: zr1 = 24'hB35331;
            default: zr1 = 24'h0;
        endcase
    endfunction
    // Key part of the square
    function [23:0] zr2(input [5:0] i);
        case (i)
            6'd0: zr2 = 24'h89E399;
            6'd1: zr2 = 24'h16FF82;
            6'd2: zr2 = 24'hF03977;
            6'd3: zr2 = 24'h9FB932;
            6'd4: zr2 = 24'h7D411F;
            6'd5: zr2 = 24'h331057;
            6'd6: zr2 = 24'h6BF08D;
            6'd7: zr2 = 24'hB8E3C7;
            6'd8: zr2 = 24'h9CFBBA;
            6'd9: zr2 = 24'h96A1DA;
            6'd10: zr2 = 24'h377925;
            6'd11: zr2 = 24'hCAE8C0;
            6'd12: zr2 = 24'hE6E96D;
            6'd13: zr2 = 24'hC9CF15;
            6'd14: zr2 = 24'h5FBD23;
            6'd15: zr2 = 24'hD283EB;
            6'd16: zr2 = 24'h635B4C;
            6'd17: zr2 = 24'hDC8AC0;
            6'd18: zr2 = 24'hAEAFB9;
            6'd19: zr2 = 24'h366C5A;
            6'd20: zr2 = 24'h26FB98;
            6'd21: zr2 = 24'h7623C4;
            6'd22: zr2 = 24'hA91AFA;
            6'd23: zr2 = 24'h2DD301;
            6'd24: zr2 = 24'hD99773;
            6'd25: zr2 = 24'h912157;
            6'd26: zr2 = 24'h56BC09;
            6'd27: zr2 = 24'h153D3A;
            6'd28: zr2 = 24'hF2655B;
            6'd29: zr2 = 24'hB77857;
            6'd30: zr2 = 24'h8759F1;
            6'd31: zr2 = 24'hAD689C;
            6'd32: zr2 = 24'hC643E6;
            6'd33: zr2 = 24'h167A34;
            6'd34: zr2 = 24'h7812F1;
            6'd35: zr2 = 24'h50FE32;
            6'd36: zr2 = 24'h671248;
            6'd37: zr2 = 24'h0AEB34;
            6'd38: zr2 = 24'h44F758;
            6'd39: zr2 = 24'h8ED5F0;
            6'd40: zr2 = 24'h01F35E;
            6'd41: zr2 = 24'h6CDA4C;
            6'd42: zr2 = 24'h3429E7;
            6'd43: zr2 = 24'h5CCEDC;
            6'd44: zr2 = 24'hFD5475;
            6'd45: zr2 = 24'hEEE1F2;
            6'd46: zr2 = 24'h88C88A;
            6'd47: zr2 = 24'h14B062;
            6'd48: zr2 = 24'h764B50;
            6'd49: zr2 = 24'h84C692;
            6'd50: zr2 = 24'hE67646;
            6'd51: zr2 = 24'h32B55D;
            6'd52: zr2 = 24'h9B02A5;
            6'd53: zr2 = 24'h767389;
            6'd54: zr2 = 24'hFA09CA;
            6'd55: zr2 = 24'h0D2329;
            6'd56: zr2 = 24'h5B86C0;
            6'd57: zr2 = 24'h210F4D;
            6'd58: zr2 = 24'h374032;
            6'd59: zr2 = 24'hF3D227;
            6'd60: zr2 = 24'hEBB734;
            6'd61: zr2 = 24'hB713B4;
            6'd62: zr2 = 24'h292AF8;
            6'd63: zr2 = 24'hBF5CB4;
            default: zr2 = 24'h0;
        endcase
    endfunction
    // Key of an index: the two parts added
    function [23:0] zk(input [9:0] i);
        zk = zr1(i[9:6]) + zr2(i[5:0]);
    endfunction
    // Key of black to move
    localparam [23:0] Z_SIDE = zk(10'd48);

    // ---- Game position (what the display shows) ------------------------------------------------------------------------------------
    reg  [255:0] G = START_BD;                   // game board
    reg  [3:0]  g_cas = 4'd15;                   // castling rights
    reg         g_epv = 1'b0;                    // en passant square valid
    reg  [5:0]  g_eps = 6'd0;                    // en passant square
    reg  [5:0]  g_kw = 6'd4, g_kb = 6'd60;       // king squares
    reg         side0 = 1'b0;                    // side to move (0 white, 1 black)
    reg  [7:0]  half = 8'd0;                     // half-move clock
    reg  [7:0]  g_ply = 8'd0;                    // half-moves played in this game
    reg         over_r = 1'b0, mode = 1'b0;      // game over, mode (0 against the computer, 1 two players)
    reg  [1:0]  phase = PH_MODE;                 // cursor phase
    reg  [2:0]  status = ST_NORMAL;              // game status
    reg  [7:0]  last_f = 8'd255, last_t = 8'd255, sel_from = 8'd255;   // last move, picked-up piece
    reg  [5:0]  prev_k = 6'd0;                   // buttons at the last tick {right, left, down, up, B, A}
    reg  [5:0]  csq = 6'd12;                     // cursor square (starts on e2)
    reg  [1:0]  ndir = 2'd0;                     // D-pad direction while a piece is held: 0 up, 1 down, 2 left, 3 right
    reg  [4:0]  nbest = 5'd31;                   // distance of the best legal square found in that direction
    reg  [5:0]  nbt = 6'd0;                      // that square
    reg  [22:0] bk_cnt = 23'd0;                  // clocks spent waiting for the book answer
    // ---- Working position (search and legality tests; equals the game position when idle) --------------------------------------------
    reg  [255:0] W = START_BD;                   // working board
    reg  [3:0]  c_cas = 4'd15;                   // castling rights at the current ply
    reg         c_epv = 1'b0;                    // en passant valid at the current ply
    reg  [5:0]  c_eps = 6'd0;                    // en passant square at the current ply
    reg  [5:0]  c_kw = 6'd4, c_kb = 6'd60;       // king squares at the current ply
    reg  signed [15:0] c_mg = 16'sd0;            // middle-game score (white's side) at the current ply
    reg  signed [15:0] c_eg = 16'sd0;            // endgame score (white's side) at the current ply
    reg  [5:0]  c_ph = 6'd0;                     // game phase at the current ply (24 = all pieces)
    reg  [23:0] c_h = 24'd0;                     // Zobrist hash at the current ply
    // ---- Current ply of the search ---------------------------------------------------------------------------------------------------
    reg  [6:0]  state = S_START;                 // state machine
    reg  [3:0]  pl = 4'd0;                       // ply
    reg  signed [15:0] p_alpha = 16'sd0, p_beta = 16'sd0, p_best = 16'sd0;   // window and best score of this node
    reg  [4:0]  p_depth = 5'd0;                  // remaining depth of a full node
    reg         p_q = 1'b0;                      // this node is a quiescence node
    reg  [2:0]  p_qd = 3'd0;                     // quiescence plies left
    reg         p_any = 1'b0, p_chk = 1'b0;      // a legal move was found, side to move is in check
    reg  [1:0]  p_pass = 2'd0;                   // generator pass: 0 captures and promotions, 1 killers, 2 the other quiet moves
    reg         p_first = 1'b0;                  // the node is playing its hash move (root: the previous best move)
    reg         p_hmv = 1'b0;                    // the node has a hash move
    reg  [13:0] p_hm = 14'd0;                    // the hash move {from, to, promo}
    reg  [13:0] p_bm = 14'd0;                    // best move so far (for the table)
    reg  [3:0]  p_made = 4'd0;                   // moves searched at this node (stops at 15)
    reg         p_nullok = 1'b0;                 // a null move is allowed (the parent did not play one)
    reg         cnull = 1'b0;                    // the child being searched is a null move
    reg         cred = 1'b0;                     // the child being searched is reduced
    reg         nored = 1'b0;                    // the next child is a re-search: no reduction
    // ---- Move generator ----------------------------------------------------------------------------------------------------------------
    reg  [2:0]  gmode = GM_FIRST;                // what to do with each legal move
    reg  [6:0]  gs = 7'd0;                       // square being generated (64 = done)
    reg  [3:0]  gd = 4'd0;                       // direction or slot
    reg  [2:0]  gk = 3'd1;                       // step along a ray
    reg  [1:0]  gpr = 2'd0;                      // promotion variant
    reg         cray = 1'b0, cprom = 1'b0;       // the ray goes on, the candidate is a promotion
    reg         cnoisy = 1'b0;                   // the candidate is a capture, en passant or promotion
    reg  [5:0]  tsq = 6'd0, msq = 6'd0;          // target square and the square in between (double pawn push)
    reg         tv = 1'b0;                       // target on the board
    reg  [5:0]  mv_f = 6'd0, mv_t = 6'd0;        // candidate move
    reg  [1:0]  mv_p = 2'd0;                     // candidate promotion piece
    reg  [3:0]  gpcr = 4'd0;                     // piece of the generator square
    // ---- Played candidate --------------------------------------------------------------------------------------------------------------
    reg         mk_ap = 1'b0;                    // the move being written is played for the game (else it is a candidate)
    reg  [3:0]  pcr = 4'd0, tcr = 4'd0;          // moving piece and the piece on the target (undo data)
    reg  [3:0]  t_cas = 4'd0;                    // castling rights after the candidate
    reg         t_epv = 1'b0;                    // en passant valid after
    reg  [5:0]  t_eps = 6'd0, t_kw = 6'd0, t_kb = 6'd0;   // en passant square and king squares after
    reg  signed [15:0] t_mg = 16'sd0, t_eg = 16'sd0;      // scores after
    reg  [5:0]  t_ph = 6'd0;                     // game phase after
    reg  [23:0] t_h = 24'd0;                     // hash after
    reg         t_irr = 1'b0;                    // pawn move or capture
    reg  [6:0]  u_ret = S_IDLE;                  // where the undo goes when it is done
    // ---- Attack scan --------------------------------------------------------------------------------------------------------------------
    reg  [5:0]  asq = 6'd0;                      // square looked at
    reg         acol = 1'b0, ahit = 1'b0;        // attacking colour, result
    reg  [4:0]  ad = 5'd0;                       // ray (0..7) or knight jump (8..15)
    reg  [2:0]  ak = 3'd1;                       // step along the ray
    reg  [6:0]  aret = S_IDLE;                   // where the scan returns
    reg  [5:0]  asq_t = 6'd0;                    // square on the ray
    reg         atv = 1'b0;                      // square on the board
    reg         a_one = 1'b0;                    // scan only the one ray ad
    // ---- Turn start --------------------------------------------------------------------------------------------------------------------
    reg         anyl_g = 1'b0, chk_g = 1'b0;     // a legal move exists, the side to move is in check
    // ---- Search control ---------------------------------------------------------------------------------------------------------------
    reg  signed [15:0] ret = 16'sd0;             // value returned by a child
    reg  [5:0]  rb_f = 6'd0, rb_t = 6'd0;        // best root move of this iteration
    reg  [1:0]  rb_p = 2'd0;                     // its promotion piece
    reg  [5:0]  pv_f = 6'd0, pv_t = 6'd0;        // best move of the last completed iteration
    reg  [1:0]  pv_p = 2'd0;                     // its promotion piece
    reg         have_pv = 1'b0;                  // an iteration has been completed
    reg         r_chk = 1'b0;                    // the side to move at the root is in check
    reg  [4:0]  it_d = 5'd1;                     // depth of the running iteration
    reg  signed [15:0] r_score = 16'sd0;         // score of the last completed iteration
    reg  [4:0]  r_depth = 5'd0;                  // depth of the last completed iteration
    reg  [26:0] clk_cnt = 27'd0;                 // clocks since the computer started thinking
    reg  [9:0]  clr = 10'd0;                     // table entry being cleared
    // ---- Root evaluation scan -------------------------------------------------------------------------------------------------------------
    reg  [6:0]  esq = 7'd0;                      // square scanned
    reg  [3:0]  e_pc = 4'd0;                     // piece of the square being added (the sums are built in t_mg, t_eg, t_ph, t_h)
    // ---- Insufficient material scan ----------------------------------------------------------------------------------------------------
    reg  [6:0]  isq = 7'd0;                      // square scanned
    reg  [3:0]  iminor = 4'd0;                   // knights and bishops
    reg         ibad = 1'b0;                     // a pawn, rook or queen
    // ---- Tapered evaluation pipeline (valid two clocks after c_mg / c_eg / c_ph change) --------------------------------------------
    reg  signed [22:0] ev_s1 = 23'sd0;           // mg * w + eg * (32 - w), w = phase weight 0..32
    reg  signed [15:0] ev_r = 16'sd0;            // evaluation from white's side

    assign busy   = (state != S_IDLE);
    assign over   = over_r;
    assign hold_p = 1'b0;
    assign bk_req = (state == S_BOOK);
    assign ply_o  = g_ply;

    // Side to move at the current ply
    wire       gside = side0 ^ pl[0];
    // King of the side to move at the current ply
    wire [5:0] ksq_c = gside ? c_kb : c_kw;

    // ---- Buttons: a button counts when it goes down (A and B are ignored while both are held: that is the way back to the menu) -----
    wire [5:0] keys = {k_r, k_l, k_d, k_u, k_b, k_a};                                  // buttons now
    wire [5:0] kp   = keys & ~prev_k;                                                  // pressed since the last tick
    wire       a_p  = kp[0] && !k_b;                                                   // A pressed alone
    wire       b_p  = kp[1] && !k_a;                                                   // B pressed alone
    wire       dmove = |kp[5:2];                                                       // a D-pad button pressed
    // Cursor after the D-pad press (stops at the board edge; up = towards rank 8, right = towards file h)
    wire [2:0] cf = csq[2:0], cr = csq[5:3];                                           // cursor file and rank
    wire [2:0] cf_n = (kp[5] && cf != 3'd7) ? cf + 3'd1 : ((kp[4] && cf != 3'd0) ? cf - 3'd1 : cf);
    wire [2:0] cr_n = (kp[2] && cr != 3'd7) ? cr + 3'd1 : ((kp[3] && cr != 3'd0) ? cr - 3'd1 : cr);
    // While a piece is held: the D-pad direction pressed (up, down, left, right in that priority)
    wire [1:0] kdir = kp[2] ? 2'd0 : (kp[3] ? 2'd1 : (kp[4] ? 2'd2 : 2'd3));
    // Step from the cursor to a legal target: file and rank difference and their sizes
    wire signed [3:0] ddf = $signed({1'b0, mv_t[2:0]}) - $signed({1'b0, cf});
    wire signed [3:0] ddr = $signed({1'b0, mv_t[5:3]}) - $signed({1'b0, cr});
    wire [3:0] adf = ddf[3] ? -ddf : ddf;
    wire [3:0] adr = ddr[3] ? -ddr : ddr;
    // Distance along the pressed direction (must be positive) and across it
    wire signed [3:0] npri = (ndir == 2'd0) ? ddr : ((ndir == 2'd1) ? -ddr : ((ndir == 2'd2) ? -ddf : ddf));
    wire [3:0] nsec = ndir[1] ? adr : adf;
    // Cost of the target: along the direction plus twice across it (so straight ahead wins over diagonal)
    wire [4:0] ncost = {1'b0, npri} + {nsec, 1'b0};

    // ---- The one read port of the working board -------------------------------------------------------------------------------------
    reg  [5:0] rsq;
    // This block picks the square the port reads in the current state
    always @* begin
        case (state)
            G_EVAL:  rsq = tsq;                 // target of the candidate
            G_EVAL2: rsq = msq;                 // square in between (double pawn push)
            K_0:     rsq = mv_f;                // moving piece
            K_0B:    rsq = mv_t;                // piece on the target
            S_IM:    rsq = isq[5:0];            // material scan
            S_EV0:   rsq = esq[5:0];            // evaluation scan
            default: rsq = gs[5:0];             // generator square (G_SQ, G_RD)
        endcase
    end
    // Piece on the square read
    wire [3:0] rd = W[4*rsq +: 4];

    // ---- Next own piece at or after the generator square, found in one clock (groups of 8 squares, then the square in the group) --
    reg  [63:0] own_m;                  // own pieces at or after gs
    integer oi;
    // This block marks the squares holding a piece of the side to move, from gs on
    always @* begin
        for (oi = 0; oi < 64; oi = oi + 1)
            own_m[oi] = (W[4*oi +: 3] != 3'd0) && (W[4*oi + 3] == gside) && (oi >= gs[5:0]);
    end
    // First set bit of 8 bits (7 when none)
    function [2:0] first8(input [7:0] v);
        casez (v)
            8'b???????1: first8 = 3'd0;
            8'b??????10: first8 = 3'd1;
            8'b?????100: first8 = 3'd2;
            8'b????1000: first8 = 3'd3;
            8'b???10000: first8 = 3'd4;
            8'b??100000: first8 = 3'd5;
            8'b?1000000: first8 = 3'd6;
            default:     first8 = 3'd7;
        endcase
    endfunction
    wire [7:0] own_g = {|own_m[63:56], |own_m[55:48], |own_m[47:40], |own_m[39:32],
                        |own_m[31:24], |own_m[23:16], |own_m[15:8], |own_m[7:0]};   // groups with an own piece
    wire [2:0] own_gi = first8(own_g);                                              // first such group
    wire [7:0] own_gb = own_m[8*own_gi +: 8];                                       // its squares
    wire [5:0] own_nx = {own_gi, first8(own_gb)};                                   // next own square
    wire       own_none = (own_g == 8'd0) || gs[6];                                 // no own piece left

    // ---- State bytes (from the game position): blue frame = cursor or picked-up piece, green frame = cursor while a piece is held ------
    wire [7:0] b_frm = (over_r || phase == PH_MODE) ? 8'd255 : ((phase == PH_PIECE) ? {2'd0, csq} : sel_from);
    wire [7:0] b_to  = (over_r || phase != PH_DEST) ? 8'd255 : {2'd0, csq};
    wire [7:0] b_pr  = 8'd0;
    assign state_o = {half, last_t, last_f, b_pr, b_to, b_frm,
                      over_r, mode, phase, status, side0,
                      (g_epv ? g_eps[2:0] : 3'd0), g_epv, g_cas, G};

    // ---- Move decoding -------------------------------------------------------------------------------------------------------------
    wire         k_ep, k_cas;           // en passant capture, castling
    wire [5:0]   k_cap, k_rkf, k_rkt;   // en passant victim square, castling rook squares
    wire [3:0]   k_newp, k_rook;        // piece on the target afterwards, castling rook
    wire [3:0]   ncas;                  // castling rights after
    wire         nepv;                  // en passant valid after
    wire [5:0]   neps, nkw, nkb;        // en passant square and king squares after
    wire signed [15:0] nmat;            // material after (not used by engine v3)
    wire         nirr;                  // pawn move or capture
    // This contains the instantiation for chess_make
    chess_make u_make (
        .pc(pcr), .tc(tcr), .frm(mv_f), .to(mv_t), .promo(mv_p), .castle(c_cas), .epv(c_epv), .eps(c_eps), .mat(16'sd0), .ksqw(c_kw), .ksqb(c_kb),
        .is_ep_o(k_ep), .capsq_o(k_cap), .newp_o(k_newp), .cas_o(k_cas), .rk_f_o(k_rkf), .rk_t_o(k_rkt), .rook_o(k_rook), .ncastle(ncas), .nepv(nepv), .neps(neps), .nmat(nmat), .nksqw(nkw), .nksqb(nkb), .irrev(nirr)
    );
    // Game phase weight of a piece type: knight and bishop 1, rook 2, queen 4
    function [5:0] phw(input [2:0] t);
        case (t)
            3'd2, 3'd3: phw = 6'd1;
            3'd4:       phw = 6'd2;
            3'd5:       phw = 6'd4;
            default:    phw = 6'd0;
        endcase
    endfunction
    // The candidate is a promotion
    wire       k_promo = (pcr[2:0] == 3'd1) && (k_newp[2:0] != 3'd1);
    // Game phase after the candidate: the captured piece leaves, a promoted piece arrives
    wire [5:0] nph = c_ph - phw(tcr[2:0]) + (k_promo ? phw(k_newp[2:0]) : 6'd0);
    // The candidate is a quiet move (killers): no capture, no en passant, no promotion
    wire       k_quiet = (tcr == 4'd0) && !k_ep && !k_promo;

    // ---- Piece-square ROM: {mg[11:0], eg[11:0]} of a piece (value included) -----------------------------------------------------------
    reg  [8:0] pst_a;                   // ROM address of the current state
    wire [23:0] pst_q;                  // ROM value (address of the previous clock)
    // ROM index of piece c on square s: black squares are mirrored
    function [8:0] pidx(input [3:0] c, input [5:0] s);
        pidx = {c[2:0], s ^ (c[3] ? 6'b111000 : 6'b000000)};
    endfunction
    // This block picks the ROM address for each state
    always @* begin
        case (state)
            P_1:     pst_a = pidx(pcr, mv_f);                          // moving piece, origin
            P_2:     pst_a = pidx(k_newp, mv_t);                       // moved piece, target
            P_3:     pst_a = pidx(tcr, mv_t);                          // captured piece
            P_4:     pst_a = pidx({~pcr[3], 3'd1}, k_cap);             // pawn taken en passant
            P_5:     pst_a = pidx(k_rook, k_rkt);                      // castling rook, target
            P_6:     pst_a = pidx(k_rook, k_rkf);                      // castling rook, origin
            default: pst_a = pidx(rd, esq[5:0]);                       // root evaluation scan
        endcase
    end
    // This contains the instantiation for chess_pst
    chess_pst u_pst (.clk(clk), .addr(pst_a), .q(pst_q));
    // Table values as 16 bits
    wire signed [15:0] pq_mg = {{4{pst_q[23]}}, pst_q[23:12]};
    wire signed [15:0] pq_eg = {{4{pst_q[11]}}, pst_q[11:0]};
    // The same values seen from white's side when the mover gains them (black's gains lower white's score)
    wire signed [15:0] mv_mg = gside ? -pq_mg : pq_mg;
    wire signed [15:0] mv_eg = gside ? -pq_eg : pq_eg;

    // ---- Zobrist key unit: one key per clock ------------------------------------------------------------------------------------------
    reg  [9:0] zi;                      // key index of the current state
    // This block picks the key index for each state
    always @* begin
        case (state)
            P_1:     zi = {pcr, mv_f};                                 // moving piece leaves its origin
            P_2:     zi = {k_newp, mv_t};                              // moved piece arrives
            P_3:     zi = {tcr, mv_t};                                 // captured piece leaves
            P_4:     zi = {~pcr[3], 3'd1, k_cap};                      // pawn taken en passant leaves
            P_5:     zi = {k_rook, k_rkt};                             // castling rook arrives
            P_6:     zi = {k_rook, k_rkf};                             // castling rook leaves
            P_7:     zi = {6'd0, c_cas};                               // old castling rights
            P_8:     zi = {6'd0, t_cas};                               // new castling rights
            P_9:     zi = {7'd4, c_eps[2:0]};                          // old en passant file
            P_10:    zi = {7'd4, t_eps[2:0]};                          // new en passant file
            S_NULL:  zi = {7'd4, c_eps[2:0]};                          // null move: en passant file goes
            S_EV2:   zi = {6'd0, c_cas};                               // root: castling rights
            S_EV3:   zi = {7'd4, c_eps[2:0]};                          // root: en passant file
            default: zi = {rd, esq[5:0]};                              // root scan: piece on the square
        endcase
    end
    // Key of the index
    wire [23:0] zkey = zk(zi);

    // ---- Search stack ------------------------------------------------------------------------------------------------------------------
    localparam SW = 221;                // stack word width
    // Word pushed for the current ply
    wire [SW-1:0] stk_w = {gs, gd, gk, gpr, cray, cprom, mv_f, mv_t, pcr, tcr,
                           c_cas, c_epv, c_eps, c_kw, c_kb, c_mg, c_eg, c_ph, c_h,
                           p_alpha, p_beta, p_best, p_depth, p_q, p_qd, p_any, p_chk, p_pass,
                           p_first, p_hmv, p_hm, p_bm, p_made, p_nullok, cnull, cred};
    // Word read for the parent ply
    wire [SW-1:0] stk_r;
    // Push enable
    wire          stk_we = (state == S_DESC);
    // This contains the instantiation for chess_stack
    chess_stack #(.W(SW)) u_stack (.clk(clk), .we(stk_we), .waddr(pl), .wdata(stk_w), .raddr(pl - 4'd1), .rdata(stk_r));

    // ---- Killer moves: two per ply, read at the current ply (valid one clock after pl changes) --------------------------------------
    wire [27:0] kr_q;                   // {killer 1, killer 2} of ply pl
    reg         kr_we;                  // write enable
    reg  [3:0]  kr_wa;                  // ply written
    reg  [27:0] kr_wd;                  // word written
    // This contains the instantiation for chess_kram
    chess_kram u_kram (.clk(clk), .we(kr_we), .waddr(kr_wa), .wdata(kr_wd), .raddr(pl), .rdata(kr_q));
    wire [13:0] k1 = kr_q[27:14];       // killer 1
    wire [13:0] k2 = kr_q[13:0];        // killer 2

    // ---- Transposition table: {check[14:0], move[13:0], score[15:0], depth[3:0], bound[1:0]}, read at c_h ------------------------------
    wire [50:0] tt_q;                   // entry at the current hash (one clock after c_h)
    reg         tt_we;                  // write enable
    reg  [8:0]  tt_wa;                  // entry written
    reg  [50:0] tt_wd;                  // entry written
    // This contains the instantiation for chess_tt
    chess_tt u_tt (.clk(clk), .we(tt_we), .waddr(tt_wa), .wdata(tt_wd), .raddr(c_h[8:0]), .rdata(tt_q));
    wire        tt_hit = (tt_q[1:0] != 2'd0) && (tt_q[50:36] == c_h[23:9]);               // entry of this position
    wire [13:0] tt_mv  = tt_q[35:22];                                                      // its move
    wire signed [15:0] tt_sc = tt_q[21:6];                                                 // its score
    wire [3:0]  tt_dp  = tt_q[5:2];                                                        // its depth
    wire [1:0]  tt_bd  = tt_q[1:0];                                                        // its bound: 1 exact, 2 lower, 3 upper

    // A step of -1, 0 or +1 times a distance, without a multiplier
    function signed [4:0] scale(input signed [1:0] st, input signed [4:0] dst);
        scale = (st == 2'sd1) ? dst : ((st == -2'sd1) ? -dst : 5'sd0);
    endfunction
    // Direction steps: N, NE, E, SE, S, SW, W, NW (file step)
    function signed [1:0] dff(input [2:0] d);
        case (d)
            3'd1, 3'd2, 3'd3: dff = 2'sd1;
            3'd5, 3'd6, 3'd7: dff = -2'sd1;
            default: dff = 2'sd0;
        endcase
    endfunction
    // Direction steps (rank step)
    function signed [1:0] drf(input [2:0] d);
        case (d)
            3'd0, 3'd1, 3'd7: drf = 2'sd1;
            3'd3, 3'd4, 3'd5: drf = -2'sd1;
            default: drf = 2'sd0;
        endcase
    endfunction
    // Knight jumps (file step)
    function signed [2:0] knf(input [2:0] i);
        case (i)
            3'd0: knf = 3'sd1;  3'd1: knf = 3'sd2;  3'd2: knf = 3'sd2;  3'd3: knf = 3'sd1;
            3'd4: knf = -3'sd1; 3'd5: knf = -3'sd2; 3'd6: knf = -3'sd2; default: knf = -3'sd1;
        endcase
    endfunction
    // Knight jumps (rank step)
    function signed [2:0] knr(input [2:0] i);
        case (i)
            3'd0: knr = 3'sd2;  3'd1: knr = 3'sd1;  3'd2: knr = -3'sd1; 3'd3: knr = -3'sd2;
            3'd4: knr = -3'sd2; 3'd5: knr = -3'sd1; 3'd6: knr = 3'sd1;  default: knr = 3'sd2;
        endcase
    endfunction

    // ---- Generator geometry ------------------------------------------------------------------------------------------------------------
    wire [2:0] gt   = gpcr[2:0];                                                       // piece type
    wire       slider = (gt == 3'd3) || (gt == 3'd4) || (gt == 3'd5);                  // bishop, rook or queen
    wire [2:0] sdir = (gt == 3'd3) ? {gd[1:0], 1'b1} : ((gt == 3'd4) ? {gd[1:0], 1'b0} : gd[2:0]);   // ray direction
    wire signed [2:0] pdr = gside ? -3'sd1 : 3'sd1;                                    // pawn rank step
    wire signed [4:0] kk5 = (gt == 3'd6) ? 5'sd1 : $signed({2'b00, gk});               // distance along the ray
    reg  signed [4:0] xf, xr;
    // This block picks the file and rank step of the current candidate
    always @* begin
        xf = 5'sd0; xr = 5'sd0;                                                        // default
        case (gt)
            3'd1: begin                                                                // pawn: push, double push, captures
                case (gd[1:0])
                    2'd0: begin xf = 5'sd0;  xr = pdr; end
                    2'd1: begin xf = 5'sd0;  xr = gside ? -5'sd2 : 5'sd2; end
                    2'd2: begin xf = -5'sd1; xr = pdr; end
                    default: begin xf = 5'sd1; xr = pdr; end
                endcase
            end
            3'd2: begin xf = knf(gd[2:0]); xr = knr(gd[2:0]); end                     // knight jumps
            default: begin xf = scale(dff(sdir), kk5); xr = scale(drf(sdir), kk5); end // rays and king steps
        endcase
    end
    wire signed [5:0] nf6 = $signed({3'b000, gs[2:0]}) + xf;                           // target file
    wire signed [5:0] nr6 = $signed({3'b000, gs[5:3]}) + xr;                           // target rank
    wire        tv_n  = (nf6 >= 0) && (nf6 <= 7) && (nr6 >= 0) && (nr6 <= 7);           // target on the board
    // Number of directions or slots of the piece (king: 8 steps and 2 castling slots)
    wire [3:0] glim = (gt == 3'd1) ? 4'd4 : ((gt == 3'd2) ? 4'd8 : ((gt == 3'd3 || gt == 3'd4) ? 4'd4 : ((gt == 3'd5) ? 4'd8 : 4'd10)));
    // Candidate classification (target square tsq read one clock after it was computed)
    wire [3:0] tocc  = rd;                                                             // target square contents (state G_EVAL)
    wire       t_empty = (tocc == 4'd0);                                               // target empty
    wire       t_enemy = !t_empty && (tocc[3] != gside);                               // target holds an enemy piece
    wire       p_start = gside ? (gs[5:3] == 3'd6) : (gs[5:3] == 3'd1);                // pawn on its start rank
    wire       p_last  = gside ? (tsq[5:3] == 3'd0) : (tsq[5:3] == 3'd7);              // pawn target on the last rank
    reg        acc;
    // This block decides whether the candidate is a move to test
    always @* begin
        if (gt == 3'd1) begin
            case (gd[1:0])
                2'd0: acc = tv && t_empty;                                             // push
                2'd1: acc = tv && p_start && t_empty;                                  // double push (square in between next)
                default: acc = tv && (t_enemy || (t_empty && c_epv && c_eps == tsq));  // capture or en passant
            endcase
        end else begin
            acc = tv && (t_empty || t_enemy);                                          // empty or enemy target
        end
    end
    // Castling: squares and rights
    wire [5:0] cbase = gside ? 6'd56 : 6'd0;                                           // home rank start
    wire       c_rs  = gside ? c_cas[2] : c_cas[0];                                    // short castling right
    wire       c_rl  = gside ? c_cas[3] : c_cas[1];                                    // long castling right
    wire [3:0] own_r = {gside, 3'd4};                                                  // own rook
    // Piece on the home rank of the side to move by file
    function [3:0] home(input [255:0] bd, input blk, input [2:0] f);
        home = blk ? bd[4*(56 + f) +: 4] : bd[4*f +: 4];
    endfunction
    wire       c_ok_s = c_rs && (home(W, gside, 3'd5) == 4'd0) && (home(W, gside, 3'd6) == 4'd0) && (home(W, gside, 3'd7) == own_r);
    wire       c_ok_l = c_rl && (home(W, gside, 3'd1) == 4'd0) && (home(W, gside, 3'd2) == 4'd0) &&
                        (home(W, gside, 3'd3) == 4'd0) && (home(W, gside, 3'd0) == own_r);

    // ---- Attack scan geometry ------------------------------------------------------------------------------------------------------------
    wire signed [5:0] anf = $signed({3'b000, asq[2:0]}) + ((ad < 5'd8) ? scale(dff(ad[2:0]), $signed({2'b00, ak})) : knf(ad[2:0]));   // file
    wire signed [5:0] anr = $signed({3'b000, asq[5:3]}) + ((ad < 5'd8) ? scale(drf(ad[2:0]), $signed({2'b00, ak})) : knr(ad[2:0]));   // rank
    wire        atv_n = (anf >= 0) && (anf <= 7) && (anr >= 0) && (anr <= 7);           // on the board
    wire [3:0]  aocc  = W[4*asq_t +: 4];                                                // piece on the ray square
    wire        a_mine = (aocc != 4'd0) && (aocc[3] == acol);                           // attacker colour
    wire [2:0]  aty   = aocc[2:0];                                                      // its type
    wire        a_pawn_dir = acol ? (ad == 5'd1 || ad == 5'd7) : (ad == 5'd3 || ad == 5'd5);   // pawn attacks along this diagonal
    wire        a_att = a_mine && ((aty == 3'd5) || (aty == 3'd4 && !ad[0]) || (aty == 3'd3 && ad[0]) ||
                                   (ak == 3'd1 && aty == 3'd6) || (ak == 3'd1 && aty == 3'd1 && a_pawn_dir));
    // End of one ray: the next ray, or the end of a one-ray scan
    wire [4:0]  ad_nx = a_one ? 5'd16 : ad + 5'd1;

    // ---- Fast legality test: the candidate's origin seen from the own king (after the candidate the king has not moved) -------------
    wire [5:0]  kown = gside ? t_kb : t_kw;                                            // own king square
    wire signed [3:0] lf = $signed({1'b0, mv_f[2:0]}) - $signed({1'b0, kown[2:0]});    // file difference
    wire signed [3:0] lr = $signed({1'b0, mv_f[5:3]}) - $signed({1'b0, kown[5:3]});    // rank difference
    wire [3:0]  alf = lf[3] ? -lf : lf;                                                // its size
    wire [3:0]  alr = lr[3] ? -lr : lr;                                                // its size
    wire        l_al = (lf == 4'sd0) || (lr == 4'sd0) || (alf == alr);                 // on a line with the king
    // Ray from the king towards the origin: N, NE, E, SE, S, SW, W, NW
    wire [2:0]  l_dir = (lf == 4'sd0) ? (lr[3] ? 3'd4 : 3'd0) :
                        (lr == 4'sd0) ? (lf[3] ? 3'd6 : 3'd2) :
                        (lf[3] ? (lr[3] ? 3'd5 : 3'd7) : (lr[3] ? 3'd3 : 3'd1));
    // The full scan is needed: king moves (castling too), en passant, a node in check, the game passes
    wire        l_full = (pcr[2:0] == 3'd6) || k_ep || p_chk || (gmode != GM_NODE);

    // ---- Search helpers ----------------------------------------------------------------------------------------------------------------
    wire signed [15:0] stand   = gside ? -ev_r : ev_r;                                 // static score for the side to move
    wire signed [15:0] v_child = -ret;                                                 // child's score from this side
    wire signed [15:0] amax    = (p_best > p_alpha) ? p_best : p_alpha;                // working alpha of a full node
    wire signed [15:0] mate_v  = -MATE + $signed({12'd0, pl});                         // mated at this ply
    wire [4:0]         dep_ext = p_depth + ((ahit && pl < EXT_PLY) ? 5'd1 : 5'd0);     // depth after the check extension
    wire [13:0]        mv14    = {mv_f, mv_t, mv_p};                                   // the candidate as 14 bits
    wire               is_hm   = p_hmv && (mv14 == p_hm);                              // candidate is the hash move (root: previous best)
    wire               is_kil  = (mv14 == k1) || (mv14 == k2);                         // candidate is a killer of this ply
    wire [4:0]         last_d  = (FIXED_DEPTH != 0) ? FIXED_DEPTH : MAX_DEPTH;         // last iteration
    wire               out_of_time = (FIXED_DEPTH == 0) && have_pv && (clk_cnt > BUDGET);   // budget used up
    wire signed [15:0] abs_best = p_best[15] ? -p_best : p_best;                       // size of the root score
    // Table cutoff allowed for a stored score (no mate scores) and the bound it carries
    wire               tt_nomate = (tt_sc < MATE_B) && (tt_sc > -MATE_B);
    wire               tt_cut  = tt_hit && (pl != 4'd0) && ({1'b0, tt_dp} >= dep_ext) && tt_nomate &&
                                 ((tt_bd == 2'd1) || (tt_bd == 2'd2 && tt_sc >= p_beta) || (tt_bd == 2'd3 && tt_sc <= p_alpha));
    // Null move: allowed, not in check, enough depth and pieces, beta not a mate score, and the static score already reaches beta
    wire               null_go = p_nullok && !ahit && (dep_ext >= NULL_DEPTH) && (c_ph >= NULL_PHASE) &&
                                 (p_beta < MATE_B) && (p_beta > -MATE_B) && (stand >= p_beta);
    // Late-move reduction of the candidate being descended into
    wire               red_now = !nored && !p_q && (pl != 4'd0) && (p_pass == 2'd2) && (p_depth >= LMR_DEPTH) && !p_chk && (p_made >= LMR_MOVES);
    // Generator early skip (state G_EVAL): the candidate's class, a quiet killer or hash move, delta pruning in quiescence
    wire               e_noisy = t_enemy || ((gt == 3'd1) && (gd[1] || p_last));                      // capture, en passant, promotion
    wire [13:0]        e_mv    = {gs[5:0], tsq, 2'd0};                                                // the candidate as a quiet move
    wire               e_kil   = (e_mv == k1) || (e_mv == k2);                                        // a killer
    wire               e_skip  = (p_pass == 2'd0) ? !e_noisy :
                                 (e_noisy || (e_kil != (p_pass == 2'd1)) || (p_hmv && e_mv == p_hm));
    // Value of a captured piece type for the delta test
    function signed [15:0] dval(input [2:0] t);
        case (t)
            3'd1: dval = 16'sd100;
            3'd2, 3'd3: dval = 16'sd300;
            3'd4: dval = 16'sd500;
            3'd5: dval = 16'sd900;
            default: dval = 16'sd0;
        endcase
    endfunction
    wire               e_delta = p_q && t_enemy && !((gt == 3'd1) && p_last) && (stand + dval(tocc[2:0]) + DELTA_M < p_alpha);
    // Rank of the square in between (double pawn push)
    wire [2:0] mr = gs[5:3] + pdr[2:0];
    // Phase weight for the tapered evaluation: phase 0..24 (more counts as 24) as 0..32, (p * 32 + 12) / 24
    reg  [5:0] phw32;
    // This block is the small phase table
    always @* begin
        case ((c_ph > 6'd24) ? 5'd24 : c_ph[4:0])
            5'd0: phw32 = 6'd0;
            5'd1: phw32 = 6'd1;
            5'd2: phw32 = 6'd3;
            5'd3: phw32 = 6'd4;
            5'd4: phw32 = 6'd5;
            5'd5: phw32 = 6'd7;
            5'd6: phw32 = 6'd8;
            5'd7: phw32 = 6'd9;
            5'd8: phw32 = 6'd11;
            5'd9: phw32 = 6'd12;
            5'd10: phw32 = 6'd13;
            5'd11: phw32 = 6'd15;
            5'd12: phw32 = 6'd16;
            5'd13: phw32 = 6'd17;
            5'd14: phw32 = 6'd19;
            5'd15: phw32 = 6'd20;
            5'd16: phw32 = 6'd21;
            5'd17: phw32 = 6'd23;
            5'd18: phw32 = 6'd24;
            5'd19: phw32 = 6'd25;
            5'd20: phw32 = 6'd27;
            5'd21: phw32 = 6'd28;
            5'd22: phw32 = 6'd29;
            5'd23: phw32 = 6'd31;
            5'd24: phw32 = 6'd32;
            default: phw32 = 6'd32;
        endcase
    end
    // The move being searched is a node's first move (hash move or the root's previous best), not a cursor pass
    wire       first_n = p_first && (gmode == GM_NODE) && !mk_ap;

    // ---- Write port of the working board: which square gets which piece ------------------------------------------------------------------
    reg        wen;
    reg  [5:0] wsq;
    reg  [3:0] wval;
    // This block picks the square, the piece and whether to write in each state (make: K_1..K_5, unmake: U_0..U_4)
    always @* begin
        wen = 1'b0; wsq = mv_f; wval = 4'd0;                                         // no write by default
        case (state)
            K_1: begin wen = 1'b1; wsq = mv_f; wval = 4'd0; end                       // origin cleared
            K_2: begin wen = 1'b1; wsq = mv_t; wval = k_newp; end                     // piece on the target
            K_3: begin wen = 1'b1; wsq = k_cap; wval = 4'd0; end                      // pawn taken en passant
            K_4: begin wen = 1'b1; wsq = k_rkf; wval = 4'd0; end                      // castling rook leaves
            K_5: begin wen = 1'b1; wsq = k_rkt; wval = k_rook; end                    // castling rook arrives
            U_0: begin wen = k_cas; wsq = k_rkt; wval = 4'd0; end                     // undo: rook leaves its target
            U_1: begin wen = k_cas; wsq = k_rkf; wval = k_rook; end                   // undo: rook back home
            U_2: begin wen = k_ep; wsq = k_cap; wval = {~pcr[3], 3'd1}; end           // undo: pawn taken en passant back
            U_3: begin wen = 1'b1; wsq = mv_t; wval = tcr; end                        // undo: target as it was
            U_4: begin wen = 1'b1; wsq = mv_f; wval = pcr; end                        // undo: moving piece back
            default: ;
        endcase
    end

    // ---- Table and killer writes ---------------------------------------------------------------------------------------------------
    // A full node at ply > 0 ends: cutoff (lower bound), all moves searched (exact or upper bound), or no legal move (mate / stalemate)
    wire par_full = (state == S_PAR) && !p_q && !cnull && !(cred && v_child > amax);                       // a full node uses a child
    wire par_cut  = par_full && (pl != 4'd0) && (v_child > p_best) && (v_child >= p_beta);                 // ... and it is a cutoff
    wire end_full = (state == G_END) && (gmode == GM_NODE) && !p_q && (p_pass == 2'd2) && (pl != 4'd0);     // all moves searched
    // Depth stored in the table (4 bits)
    wire [3:0] dp4 = (p_depth > 5'd15) ? 4'd15 : p_depth[3:0];
    // This block forms the table and killer writes of the current state
    always @* begin
        tt_we = 1'b0; tt_wa = c_h[8:0]; tt_wd = 51'd0;                               // no table write by default
        kr_we = 1'b0; kr_wa = pl; kr_wd = {mv14, k1};                                // no killer write by default
        if (state == S_CLR) begin
            tt_we = 1'b1; tt_wa = clr[8:0];                                          // clear the table
            kr_we = (clr < 10'd16); kr_wa = clr[3:0]; kr_wd = 28'd0;                 // and the killers
        end else if (par_cut) begin
            tt_we = 1'b1; tt_wd = {c_h[23:9], mv14, v_child, dp4, 2'd2};             // lower bound
            kr_we = k_quiet && (mv14 != k1);                                         // a quiet cutoff move is the new killer 1
        end else if (end_full) begin
            tt_we = 1'b1;
            if (!p_any) tt_wd = {c_h[23:9], 14'd0, p_chk ? mate_v : 16'sd0, dp4, 2'd1};              // mate or stalemate
            else        tt_wd = {c_h[23:9], p_bm, p_best, dp4, (p_best > p_alpha) ? 2'd1 : 2'd3};     // exact or upper bound
        end
    end

    // ---- Tapered evaluation pipeline: (mg * w + eg * (32 - w)) >> 5 (two multipliers, the division is a shift) --------------------
    // This block computes the evaluation of the current ply in two clocks
    always @(posedge clk) begin
        ev_s1 <= c_mg * $signed({1'b0, phw32}) + c_eg * $signed({1'b0, 6'd32 - phw32});   // weighted sum
        ev_r  <= ev_s1[20:5];                                                        // divided by 32 (rounded down)
    end

    // ---- The state machine ------------------------------------------------------------------------------------------------------------
    // This block is the whole chess machine; a reset or restart starts a new game, otherwise one state per clock
    always @(posedge clk) begin
        clk_cnt <= (clk_cnt == 27'h7FFFFFF) ? clk_cnt : clk_cnt + 27'd1;            // think clock (stops at its maximum)
        if (rst || restart) begin
            state <= S_START;                                                       // new game
        end else begin
            case (state)
                // New game: start position and the mode choice screen
                S_START: begin
                    G <= START_BD; W <= START_BD;                                   // both boards
                    g_cas <= 4'd15; g_epv <= 1'b0; g_eps <= 6'd0; g_kw <= 6'd4; g_kb <= 6'd60;   // game extras
                    c_cas <= 4'd15; c_epv <= 1'b0; c_eps <= 6'd0; c_kw <= 6'd4; c_kb <= 6'd60;   // working extras
                    side0 <= 1'b0; half <= 8'd0; g_ply <= 8'd0; over_r <= 1'b0; mode <= 1'b0; phase <= PH_MODE; status <= ST_NORMAL;
                    last_f <= 8'd255; last_t <= 8'd255; sel_from <= 8'd255;
                    prev_k <= 6'd0; csq <= 6'd12; pl <= 4'd0; p_first <= 1'b0;
                    state <= S_IDLE;
                end
                // Wait for a tick; ticks are ignored after the game is over
                S_IDLE: begin
                    if (ev_tick && !over_r) state <= S_EV;
                end
                // A tick: look at the buttons (a press counts once) and do what the phase asks
                S_EV: begin
                    prev_k <= keys; pl <= 4'd0;
                    if (phase == PH_MODE) begin
                        if (a_p) state <= S_BT0;                                    // A: start the game
                        else begin if (b_p || dmove) mode <= ~mode; state <= S_IDLE; end   // B or D-pad: other mode
                    end else if (!mode && side0) begin
                        bk_cnt <= 23'd0; state <= S_BOOK;                           // the computer moves: book first
                    end else if (phase == PH_PIECE) begin
                        if (a_p) begin gmode <= GM_FSEL; gs <= 7'd0; state <= G_SQ; end    // A: pick up the piece if it can move
                        else begin csq <= {cr_n, cf_n}; state <= S_IDLE; end              // D-pad: move the cursor
                    end else begin
                        if (b_p || (a_p && csq == sel_from[5:0])) begin                    // B, or A on the piece: put it back
                            phase <= PH_PIECE; csq <= sel_from[5:0]; sel_from <= 8'd255; state <= S_IDLE;
                        end else if (a_p) begin gmode <= GM_FIND; gs <= 7'd0; state <= G_SQ; end   // A: play it here (legal by construction)
                        else if (dmove) begin                                              // D-pad: nearest legal square that way
                            ndir <= kdir; nbest <= 5'd31; gmode <= GM_NEXTT; gs <= 7'd0; state <= G_SQ;
                        end else state <= S_IDLE;
                    end
                end
                // Wait for the RP2350's book answer for this ply: a book move is played if it is legal, otherwise (or after BOOK_WAIT) search
                S_BOOK: begin
                    if (bk_tag == g_ply) begin
                        if (bk_ok) begin gmode <= GM_BOOK; gs <= 7'd0; state <= G_SQ; end
                        else state <= S_SRCH;
                    end else if (bk_cnt >= BOOK_WAIT) state <= S_SRCH;
                    else bk_cnt <= bk_cnt + 23'd1;
                end
                // Start of a turn: is the king in check
                S_BT0: begin
                    pl <= 4'd0; asq <= side0 ? g_kb : g_kw; acol <= ~side0; a_one <= 1'b0; aret <= S_BT1; state <= A_INIT;
                end
                // Find the first legal move (and whether there is one)
                S_BT1: begin
                    chk_g <= ahit; gmode <= GM_FIRST; anyl_g <= 1'b0; gs <= 7'd0; state <= G_SQ;
                end
                // Status: no move is mate or stalemate, then the 50-move rule, then too little material, else check or normal
                S_BT2: begin
                    phase <= PH_PIECE; sel_from <= 8'd255;
                    if (!anyl_g) begin status <= chk_g ? ST_MATED : ST_STALE; over_r <= 1'b1; state <= S_IDLE; end
                    else if (half >= 8'd100) begin status <= ST_D50; over_r <= 1'b1; state <= S_IDLE; end
                    else begin isq <= 7'd0; iminor <= 4'd0; ibad <= 1'b0; state <= S_IM; end
                end
                // Count the pieces: any pawn, rook or queen, or more than one knight or bishop means play goes on
                S_IM: begin
                    if (isq[6]) begin
                        if (!ibad && iminor <= 4'd1) begin status <= ST_DMAT; over_r <= 1'b1; end
                        else status <= chk_g ? ST_CHECK : ST_NORMAL;
                        state <= S_IDLE;
                    end else begin
                        if (rd[2:0] == 3'd1 || rd[2:0] == 3'd4 || rd[2:0] == 3'd5) ibad <= 1'b1;
                        if (rd[2:0] == 3'd2 || rd[2:0] == 3'd3) iminor <= (iminor == 4'd15) ? iminor : iminor + 4'd1;
                        isq <= isq + 7'd1;
                    end
                end
                // Play the move in mv_f, mv_t, mv_p for the game (the working board equals the game board here)
                S_APMK: begin
                    mk_ap <= 1'b1; state <= K_0;
                end
                // Make it the game position, the other side moves, then the next turn begins; a player's move leaves the cursor on its target
                S_APC: begin
                    G <= W;                                                         // game board
                    g_cas <= t_cas; g_epv <= t_epv; g_eps <= t_eps; g_kw <= t_kw; g_kb <= t_kb;
                    c_cas <= t_cas; c_epv <= t_epv; c_eps <= t_eps; c_kw <= t_kw; c_kb <= t_kb;
                    side0 <= ~side0;
                    g_ply <= g_ply + 8'd1;
                    half <= t_irr ? 8'd0 : ((half == 8'd255) ? half : half + 8'd1);
                    last_f <= {2'd0, mv_f}; last_t <= {2'd0, mv_t};
                    if (mode || !side0) csq <= mv_t;
                    state <= S_BT0;
                end

                // ---- Move generator ---------------------------------------------------------------------------------------------------------
                // Next square: jump to the next own piece
                G_SQ: begin
                    if (own_none) state <= G_END;
                    else begin gs <= {1'b0, own_nx}; state <= G_SQ1; end
                end
                // The own piece found: read it
                G_SQ1: begin gpcr <= rd; gd <= 4'd0; gk <= 3'd1; gpr <= 2'd0; state <= G_ADDR; end
                // Target square of the current direction and step; castling only in the quiet passes of a search node
                G_ADDR: begin
                    if (gd >= glim) begin gs <= gs + 7'd1; state <= G_SQ; end
                    else if (gt == 3'd6 && gd >= 4'd8) begin
                        if (gmode == GM_NODE && (p_pass == 2'd0 || p_q)) begin gs <= gs + 7'd1; state <= G_SQ; end
                        else state <= G_C0;
                    end
                    else begin tsq <= {nr6[2:0], nf6[2:0]}; tv <= tv_n; msq <= {mr, gs[2:0]}; state <= G_EVAL; end
                end
                // Is it a move to test (the ray goes on past empty squares, a pawn reaching the last rank tries four pieces)
                G_EVAL: begin
                    if (gt == 3'd1 && gd[1:0] == 2'd1) begin
                        if (acc) state <= G_EVAL2;                                   // double push: look at the square in between
                        else begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    end else if (!acc) begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    else if (gmode == GM_NODE && (e_skip || e_delta)) begin                  // not this pass, or delta pruned:
                        if (slider && t_empty && gk != 3'd7) begin gk <= gk + 3'd1; state <= G_ADDR; end   // the ray goes on
                        else begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    end else begin
                        mv_f <= gs[5:0]; mv_t <= tsq; mv_p <= 2'd0; gpr <= 2'd0;
                        cray <= slider && t_empty && (gk != 3'd7);
                        cprom <= (gt == 3'd1) && p_last;
                        cnoisy <= t_enemy || ((gt == 3'd1) && (gd[1] || p_last));
                        state <= G_MK;
                    end
                end
                // Double pawn push, second look: the square in between must be empty too
                G_EVAL2: begin
                    if (rd != 4'd0) begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    else begin
                        mv_f <= gs[5:0]; mv_t <= tsq; mv_p <= 2'd0; gpr <= 2'd0;
                        cray <= 1'b0; cprom <= 1'b0; cnoisy <= 1'b0; state <= G_MK;
                    end
                end
                // The parent's generator square is back: read its piece again
                G_RD: begin gpcr <= rd; state <= G_ADV; end
                // Castling: rights and empty squares, the king not in check, and the square it passes not attacked
                G_C0: begin
                    if ((gd == 4'd8) ? c_ok_s : c_ok_l) begin
                        asq <= cbase + 6'd4; acol <= ~gside; a_one <= 1'b0; aret <= G_C1; state <= A_INIT;
                    end else begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                end
                G_C1: begin
                    if (ahit) begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    else begin asq <= (gd == 4'd8) ? (cbase + 6'd5) : (cbase + 6'd3); acol <= ~gside; a_one <= 1'b0; aret <= G_C2; state <= A_INIT; end
                end
                G_C2: begin
                    if (ahit) begin cray <= 1'b0; cprom <= 1'b0; state <= G_ADV; end
                    else begin
                        mv_f <= cbase + 6'd4; mv_t <= (gd == 4'd8) ? (cbase + 6'd6) : (cbase + 6'd2); mv_p <= 2'd0; gpr <= 2'd0;
                        cray <= 1'b0; cprom <= 1'b0; cnoisy <= 1'b0; state <= G_MK;
                    end
                end
                // A candidate: a search node keeps only the moves of its pass (never the hash move again: it was searched first)
                G_MK: begin
                    if (gmode == GM_NODE && (is_hm || ((p_pass == 2'd0) ? !cnoisy : (cnoisy || (is_kil != (p_pass == 2'd1))))))
                        state <= G_ADV;
                    else begin mk_ap <= 1'b0; state <= K_0; end
                end
                // Write the move into the working board, one square per clock (the write itself is after this block)
                K_0:  begin pcr <= rd; state <= K_0B; end                           // moving piece
                K_0B: begin tcr <= rd; state <= first_n ? K_V : K_1; end            // piece on the target (a hash move is checked first)
                // Hash move check: an own piece on the origin and no own piece on the target, else the node goes on with its passes
                K_V: begin
                    if (pcr == 4'd0 || pcr[3] != gside || (tcr != 4'd0 && tcr[3] == gside)) state <= S_P0;
                    else state <= K_1;
                end
                // The new castling rights, en passant square, king squares, phase are known now; the origin square is cleared
                K_1: begin
                    t_cas <= ncas; t_epv <= nepv; t_eps <= neps; t_kw <= nkw; t_kb <= nkb; t_irr <= nirr;
                    t_mg <= c_mg; t_eg <= c_eg; t_ph <= nph; t_h <= c_h;
                    state <= K_2;
                end
                K_2: state <= k_ep ? K_3 : (k_cas ? K_4 : (mk_ap ? S_APC : K_J));
                K_3: state <= k_cas ? K_4 : (mk_ap ? S_APC : K_J);
                K_4: state <= K_5;
                K_5: state <= mk_ap ? S_APC : K_J;
                // A candidate is written: is the mover's king attacked now (full scan, the one ray through the origin, or nothing)
                K_J: begin
                    if (l_full) begin
                        asq <= gside ? t_kb : t_kw; acol <= ~gside; a_one <= 1'b0; aret <= G_JUDGE; state <= A_INIT;
                    end else if (l_al) begin
                        asq <= kown; acol <= ~gside; a_one <= 1'b1; aret <= G_JUDGE; ad <= {2'd0, l_dir}; ak <= 3'd1; ahit <= 1'b0; state <= A_ADDR;
                    end else begin
                        ahit <= 1'b0; state <= G_JUDGE;
                    end
                end
                // Attacked: not legal, take it back. Legal: a search node scores it and goes deeper; a cursor pass takes it back and uses it
                G_JUDGE: begin
                    if (ahit) begin u_ret <= first_n ? S_P0 : G_ADV; state <= U_0; end
                    else if (gmode == GM_NODE) begin p_any <= 1'b1; state <= P_1; end
                    else begin u_ret <= G_LEG; state <= U_0; end
                end
                // Next candidate: next promotion piece, next square along the ray, or next direction
                G_ADV: begin
                    if (cprom && gpr != 2'd3) begin gpr <= gpr + 2'd1; mv_p <= gpr + 2'd1; state <= G_MK; end
                    else if (cray) begin gk <= gk + 3'd1; state <= G_ADDR; end
                    else begin gd <= gd + 4'd1; gk <= 3'd1; gpr <= 2'd0; state <= G_ADDR; end
                end
                // A legal move of a cursor pass (the working board is already back)
                G_LEG: begin
                    case (gmode)
                        // Turn start: there is a legal move
                        GM_FIRST: begin anyl_g <= 1'b1; state <= G_FIN; end
                        // The piece under the cursor can move: pick it up
                        GM_FSEL: begin
                            if (mv_f == csq) begin sel_from <= {2'd0, csq}; csq <= mv_t; phase <= PH_DEST; state <= G_FIN; end
                            else state <= G_ADV;
                        end
                        // The picked-up piece can go to the cursor square: play it (a promotion becomes a queen)
                        GM_FIND: begin
                            if (mv_f == sel_from[5:0] && mv_t == csq && mv_p == 2'd0) state <= S_APMK;
                            else state <= G_ADV;
                        end
                        // D-pad while a piece is held: keep the closest legal target in the pressed direction
                        GM_NEXTT: begin
                            if (mv_f == sel_from[5:0] && mv_p == 2'd0 && !npri[3] && npri != 4'sd0 && ncost < nbest) begin
                                nbest <= ncost; nbt <= mv_t;
                            end
                            state <= G_ADV;
                        end
                        // Book: the book move is legal here, play it
                        GM_BOOK: begin
                            if (mv14 == bk_mv) state <= S_APMK;
                            else state <= G_ADV;
                        end
                        default: state <= G_ADV;
                    endcase
                end
                // A cursor pass ended early
                G_FIN: begin
                    if (gmode == GM_FIRST) state <= S_BT2;
                    else state <= S_IDLE;
                end
                // All squares done: a search node ends its pass or returns; a cursor pass finishes (nothing found: nothing changes)
                G_END: begin
                    case (gmode)
                        GM_NODE: begin
                            if (p_q) begin ret <= p_alpha; state <= S_RET; end                         // quiescence: best bound
                            else if (p_pass != 2'd2) begin p_pass <= p_pass + 2'd1; gs <= 7'd0; state <= G_SQ; end   // next pass
                            else if (pl == 4'd0) state <= S_ITEND;                                     // root: iteration done
                            else begin
                                ret <= p_any ? p_best : (p_chk ? mate_v : 16'sd0);                     // best, mate or stalemate
                                state <= S_RET;
                            end
                        end
                        GM_FIRST: state <= S_BT2;
                        GM_NEXTT: begin if (nbest != 5'd31) csq <= nbt; state <= S_IDLE; end    // move there (none: stay)
                        GM_BOOK: state <= S_SRCH;                                                // book move not legal: search
                        default: state <= S_IDLE;
                    endcase
                end

                // ---- Unmake: put the candidate's squares back (the write itself is after this block) ---------------------------------------------
                U_0: state <= k_cas ? U_1 : (k_ep ? U_2 : U_3);                       // castling rook off its target (skip what is not needed)
                U_1: state <= U_2;                                                   // castling rook home
                U_2: state <= U_3;                                                   // pawn taken en passant back
                U_3: state <= U_4;                                                   // target square back
                U_4: state <= u_ret;                                                 // origin square back, then go on

                // ---- Table and hash update of a legal candidate (the ROM value of each address arrives one clock later) ---------------------
                P_1: begin t_h <= t_h ^ zkey; state <= P_2; end                      // address: moving piece at its origin; key off
                P_2: begin t_mg <= t_mg - mv_mg; t_eg <= t_eg - mv_eg; t_h <= t_h ^ zkey; state <= P_3; end      // origin value off, key on target
                P_3: begin
                    t_mg <= t_mg + mv_mg; t_eg <= t_eg + mv_eg;                      // target value on
                    if (tcr != 4'd0) t_h <= t_h ^ zkey;                              // captured piece's key off
                    state <= P_4;
                end
                P_4: begin
                    if (tcr != 4'd0) begin t_mg <= t_mg + mv_mg; t_eg <= t_eg + mv_eg; end      // captured piece off (good for the mover)
                    if (k_ep) t_h <= t_h ^ zkey;                                     // pawn taken en passant: key off
                    state <= P_5;
                end
                P_5: begin
                    if (k_ep) begin t_mg <= t_mg + mv_mg; t_eg <= t_eg + mv_eg; end              // pawn taken en passant off
                    if (k_cas) t_h <= t_h ^ zkey;                                    // castling rook: key on its target
                    state <= P_6;
                end
                P_6: begin
                    if (k_cas) begin t_mg <= t_mg + mv_mg; t_eg <= t_eg + mv_eg; t_h <= t_h ^ zkey; end      // rook on its target, key off its origin
                    state <= P_7;
                end
                P_7: begin
                    if (k_cas) begin t_mg <= t_mg - mv_mg; t_eg <= t_eg - mv_eg; end              // castling rook off its origin
                    if (c_cas != t_cas) t_h <= t_h ^ zkey;                           // old castling rights key off
                    state <= P_8;
                end
                P_8: begin
                    if (c_cas != t_cas) t_h <= t_h ^ zkey;                           // new castling rights key on
                    state <= P_9;
                end
                P_9: begin if (c_epv) t_h <= t_h ^ zkey; state <= P_10; end          // old en passant file key off
                P_10: begin
                    t_h <= t_h ^ (t_epv ? zkey : 24'd0) ^ Z_SIDE;                    // new en passant file key on, the other side moves
                    cnull <= 1'b0; cred <= red_now;                                  // a normal child, reduced or not
                    state <= S_DESC;
                end

                // ---- Attack scan: is square asq attacked by colour acol on the working board (a_one: only the ray ad) ---------------------------
                A_INIT: begin ad <= 5'd0; ak <= 3'd1; ahit <= 1'b0; state <= A_ADDR; end
                A_ADDR: begin
                    if (ad == 5'd16) state <= A_DONE;
                    else begin asq_t <= {anr[2:0], anf[2:0]}; atv <= atv_n; state <= A_EVAL; end
                end
                A_EVAL: begin
                    if (!atv) begin ad <= ad_nx; ak <= 3'd1; state <= A_ADDR; end
                    else if (ad < 5'd8) begin
                        if (aocc == 4'd0) begin
                            if (ak == 3'd7) begin ad <= ad_nx; ak <= 3'd1; end else ak <= ak + 3'd1;
                            state <= A_ADDR;
                        end else if (a_att) begin ahit <= 1'b1; state <= A_DONE; end
                        else begin ad <= ad_nx; ak <= 3'd1; state <= A_ADDR; end
                    end else begin
                        if (aocc == {acol, 3'd2}) begin ahit <= 1'b1; state <= A_DONE; end
                        else begin ad <= ad + 5'd1; state <= A_ADDR; end
                    end
                end
                A_DONE: state <= aret;

                // ---- Search: iterative deepening -------------------------------------------------------------------------------------------
                // The computer starts thinking: clear the clock, the table and the killers
                S_SRCH: begin
                    clk_cnt <= 27'd0; have_pv <= 1'b0; it_d <= 5'd1; pl <= 4'd0; clr <= 10'd0; state <= S_CLR;
                end
                // One table entry per clock (the first 16 clocks clear the killers too), then: is the root in check
                S_CLR: begin
                    if (clr == 10'd511) begin
                        asq <= side0 ? c_kb : c_kw; acol <= ~side0; a_one <= 1'b0; aret <= S_RCHK; state <= A_INIT;
                    end
                    clr <= clr + 10'd1;
                end
                // Root check known: scan the board for the scores, the phase and the hash
                S_RCHK: begin
                    r_chk <= ahit;
                    esq <= 7'd0; t_mg <= 16'sd0; t_eg <= 16'sd0; t_ph <= 6'd0; t_h <= 24'd0; e_pc <= 4'd0; state <= S_EV0;
                end
                // Evaluation scan, first clock of a square: the ROM reads the square's table value, the key of the piece is added
                S_EV0: begin
                    if (esq[6]) state <= S_EV2;
                    else begin
                        e_pc <= rd;
                        if (rd != 4'd0) t_h <= t_h ^ zkey;
                        t_ph <= t_ph + phw(rd[2:0]);
                        state <= S_EV1;
                    end
                end
                // Second clock: add the table values with the piece's sign
                S_EV1: begin
                    if (e_pc != 4'd0) begin
                        t_mg <= e_pc[3] ? (t_mg - pq_mg) : (t_mg + pq_mg);
                        t_eg <= e_pc[3] ? (t_eg - pq_eg) : (t_eg + pq_eg);
                    end
                    esq <= esq + 7'd1; state <= S_EV0;
                end
                // Castling rights key, then the en passant file and the side to move
                S_EV2: begin t_h <= t_h ^ zkey; state <= S_EV3; end
                S_EV3: begin t_h <= t_h ^ (c_epv ? zkey : 24'd0) ^ (side0 ? Z_SIDE : 24'd0); state <= S_EV4; end
                // Root position values ready
                S_EV4: begin
                    c_mg <= t_mg; c_eg <= t_eg; c_ph <= t_ph; c_h <= t_h; state <= S_ITST;
                end
                // Start an iteration at the root: full window, the previous best move first
                S_ITST: begin
                    pl <= 4'd0;
                    p_alpha <= NINF; p_beta <= INF; p_best <= NINF; p_depth <= it_d; p_q <= 1'b0; p_any <= 1'b0; p_chk <= r_chk;
                    p_pass <= 2'd0; gmode <= GM_NODE; p_made <= 4'd0; nored <= 1'b0; cnull <= 1'b0; cred <= 1'b0;
                    p_hmv <= have_pv; p_hm <= {pv_f, pv_t, pv_p};
                    if (have_pv) begin p_first <= 1'b1; mv_f <= pv_f; mv_t <= pv_t; mv_p <= pv_p; gpr <= pv_p; mk_ap <= 1'b0; state <= K_0; end
                    else begin p_first <= 1'b0; gs <= 7'd0; state <= G_SQ; end
                end
                // Go one ply deeper: push this ply, the child gets the position after the move and the negated window
                S_DESC: begin
                    c_cas <= t_cas; c_epv <= t_epv; c_eps <= t_eps; c_kw <= t_kw; c_kb <= t_kb;
                    c_mg <= t_mg; c_eg <= t_eg; c_ph <= t_ph; c_h <= t_h;
                    p_alpha <= -p_beta; nored <= 1'b0;
                    pl <= pl + 4'd1;
                    if (p_q) begin
                        p_beta <= -p_alpha; p_qd <= p_qd - 3'd1; state <= S_QENT;    // child of a quiescence node
                    end else if (cnull) begin
                        p_beta <= -(p_beta - 16'sd1); p_depth <= p_depth - ((p_depth >= 5'd6) ? 5'd4 : 5'd3);   // null move: R = 2 or 3
                        p_nullok <= 1'b0; state <= S_NENT;
                    end else begin
                        p_beta <= -amax; p_depth <= p_depth - (cred ? 5'd2 : 5'd1);   // child of a full node (reduced: one ply less)
                        p_nullok <= 1'b1; state <= S_NENT;
                    end
                end
                // Child of a full node: stop when the time is up, else look whether the side to move is in check
                S_NENT: begin
                    if (out_of_time) state <= S_ABORT;
                    else begin asq <= ksq_c; acol <= ~gside; a_one <= 1'b0; aret <= S_NCHK; state <= A_INIT; end
                end
                // In check: one more ply. No depth left (or the stack is full): quiescence. Table cutoff, null move, or the moves
                S_NCHK: begin
                    p_chk <= ahit;
                    if (dep_ext == 5'd0 || pl >= MAX_PLY - 1) begin p_qd <= Q_PLIES; state <= S_QST; end
                    else if (tt_cut) begin ret <= tt_sc; state <= S_RET; end
                    else begin
                        p_depth <= dep_ext; p_q <= 1'b0; p_best <= NINF; p_any <= 1'b0; p_pass <= 2'd0; p_made <= 4'd0;
                        p_hmv <= tt_hit && (tt_mv[13:8] != tt_mv[7:2]); p_hm <= tt_mv; p_bm <= 14'd0; p_first <= 1'b0;
                        cnull <= 1'b0; cred <= 1'b0;
                        gmode <= GM_NODE;
                        if (null_go) begin
                            t_cas <= c_cas; t_epv <= 1'b0; t_eps <= c_eps; t_kw <= c_kw; t_kb <= c_kb;   // null move: same board,
                            t_mg <= c_mg; t_eg <= c_eg; t_ph <= c_ph; t_h <= c_h ^ Z_SIDE;               // the other side moves
                            state <= S_NULL;
                        end else state <= S_MOVES;
                    end
                end
                // Null move: the en passant file key goes, then down one ply with the window (-beta, -beta + 1)
                S_NULL: begin
                    if (c_epv) t_h <= t_h ^ zkey;
                    cnull <= 1'b1; cred <= 1'b0; state <= S_DESC;
                end
                // The moves of a full node: the hash move first, else the passes
                S_MOVES: begin
                    if (p_hmv) begin p_first <= 1'b1; mv_f <= p_hm[13:8]; mv_t <= p_hm[7:2]; mv_p <= p_hm[1:0]; gpr <= p_hm[1:0]; mk_ap <= 1'b0; state <= K_0; end
                    else begin p_first <= 1'b0; gs <= 7'd0; state <= G_SQ; end
                end
                // The hash move is done (searched, illegal or not playable): the passes start
                S_P0: begin p_first <= 1'b0; p_pass <= 2'd0; gs <= 7'd0; state <= G_SQ; end
                // Child of a quiescence node
                S_QENT: begin
                    if (out_of_time) state <= S_ABORT;
                    else state <= S_QW;
                end
                // One clock for the evaluation pipeline
                S_QW: state <= S_QST;
                // Quiescence node: stand pat, then the captures
                S_QST: begin
                    if (stand >= p_beta) begin ret <= stand; state <= S_RET; end
                    else if (p_qd == 3'd0 || pl >= MAX_PLY - 1) begin ret <= stand; state <= S_RET; end
                    else begin
                        if (stand > p_alpha) p_alpha <= stand;
                        p_q <= 1'b1; p_pass <= 2'd0; p_first <= 1'b0; p_hmv <= 1'b0; cnull <= 1'b0; cred <= 1'b0;
                        gmode <= GM_NODE;
                        asq <= ksq_c; acol <= ~gside; a_one <= 1'b0; aret <= S_QCHK; state <= A_INIT;   // in check?
                    end
                end
                // Quiescence node: check known, now the captures
                S_QCHK: begin
                    p_chk <= ahit; gs <= 7'd0; state <= G_SQ;
                end
                // A node returns its value in ret: the parent's word comes back from the stack
                S_RET: state <= S_POP;
                // Back to the parent ply, then take its move back (a null move has nothing to take back)
                S_POP: begin
                    {gs, gd, gk, gpr, cray, cprom, mv_f, mv_t, pcr, tcr,
                     c_cas, c_epv, c_eps, c_kw, c_kb, c_mg, c_eg, c_ph, c_h,
                     p_alpha, p_beta, p_best, p_depth, p_q, p_qd, p_any, p_chk, p_pass,
                     p_first, p_hmv, p_hm, p_bm, p_made, p_nullok, cnull, cred} <= stk_r;
                    mv_p <= stk_r[SW-15 -: 2];                                      // the promotion piece is the generator's variant
                    pl <= pl - 4'd1;
                    u_ret <= S_PAR;
                    state <= stk_r[1] ? S_PAR : U_0;                                // stk_r[1] = cnull: nothing to take back
                end
                // The parent uses the child's score: null-move cutoff, re-search of a reduced move, cutoff, new alpha or new best
                S_PAR: begin
                    if (p_q) begin
                        if (v_child >= p_beta) begin ret <= v_child; state <= S_RET; end
                        else begin if (v_child > p_alpha) p_alpha <= v_child; state <= G_RD; end
                    end else if (cnull) begin
                        if (v_child >= p_beta) begin ret <= (v_child >= MATE_B) ? p_beta : v_child; state <= S_RET; end
                        else begin cnull <= 1'b0; state <= S_MOVES; end
                    end else if (cred && v_child > amax) begin
                        cred <= 1'b0; nored <= 1'b1; mk_ap <= 1'b0; state <= K_0;     // reduced move looks good: search it again fully
                    end else begin
                        p_made <= (p_made == 4'd15) ? p_made : p_made + 4'd1;
                        if (v_child > p_best) begin
                            p_best <= v_child; p_bm <= mv14;
                            if (pl == 4'd0) begin rb_f <= mv_f; rb_t <= mv_t; rb_p <= mv_p; end
                        end
                        if (par_cut) begin ret <= v_child; state <= S_RET; end
                        else if (p_first) state <= S_P0;
                        else state <= G_RD;
                    end
                end
                // An iteration is complete: keep its best move; go one ply deeper unless it is the last one or a mate was found
                S_ITEND: begin
                    pv_f <= rb_f; pv_t <= rb_t; pv_p <= rb_p; have_pv <= 1'b1; r_score <= p_best; r_depth <= it_d;
                    if (it_d == last_d || abs_best > MATE_B) state <= S_DONE;
                    else begin it_d <= it_d + 5'd1; state <= S_ITST; end
                end
                // Out of time in the middle of an iteration: the working position goes back to the game position
                S_ABORT: begin
                    W <= G; state <= S_DONE;
                end
                // Play the best move of the last completed iteration
                S_DONE: begin
                    pl <= 4'd0; p_first <= 1'b0;
                    c_cas <= g_cas; c_epv <= g_epv; c_eps <= g_eps; c_kw <= g_kw; c_kb <= g_kb;
                    mv_f <= pv_f; mv_t <= pv_t; mv_p <= pv_p; state <= S_APMK;
                end
                default: state <= S_START;
            endcase
            // The one write port of the working board
            if (wen) W[4*wsq +: 4] <= wval;
        end
    end
endmodule

`default_nettype wire
