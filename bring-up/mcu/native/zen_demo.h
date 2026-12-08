#ifndef ZEN_DEMO_H
#define ZEN_DEMO_H

#ifdef __cplusplus
extern "C" {
#endif

// Run once. Each log call receives one complete, null-terminated line.
void zen_demo_run(void (*log_line)(const char *));

#ifdef __cplusplus
}
#endif

#endif
