project = "Zen"
author = "Vicharak"
html_title = "Zen Documentation"
html_permalinks = False

extensions = [
    "myst_parser",
    "sphinx.ext.autosectionlabel",
    "sphinx.ext.todo",
    "sphinx.ext.mathjax",
    "sphinx_design",
]

exclude_patterns = ["_build", "README.md", "Thumbs.db", ".DS_Store"]
source_suffix = {".rst": "restructuredtext", ".md": "markdown"}
root_doc = "index"
autosectionlabel_prefix_document = True
myst_enable_extensions = ["html_admonition", "html_image", "colon_fence"]

html_theme = "sphinxawesome_theme"
html_theme_options = {
    "show_prev_next": True,
    "show_breadcrumbs": True,
}
