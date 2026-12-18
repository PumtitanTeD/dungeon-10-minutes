class_name UiSkinMap
extends Resource
## v0.8.1 UI skin mapping: UI role -> art file + 9-slice settings. One file
## (data/ui_skin/ui_skin_map.tres) for the whole skin. New art is a file drop-in: replace the
## PNG in `folder` with the same name. If a role's file is missing, that role keeps the
## code-drawn style (M55UiKit).
##
## Role keys (all optional except file):
##   file         PNG name inside `folder`
##   margins      [left, top, right, bottom] 9-slice margins in art pixels
##   content      [left, top, right, bottom] text padding in UI pixels
##   scale        UI pixels per art pixel (0.5 for 2x art)
##   tile         [horizontal, vertical]: true = tile edges and centre, false = stretch
##   expand       art pixels drawn outside the control on every side (glow)
##   font_color   text colour on this art, as hex ("ffd98a")
##   height       fixed UI height (ribbons)

@export var folder := "res://assets/ui/skin/"
@export var roles: Dictionary = {}
