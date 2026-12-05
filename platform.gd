extends Reference
# Detecta se o jogo roda em celular (ou foi aberto com --touch para testar os controles no PC).

# contornos pretos: desligados (o jogo não usa mais)
const OUTLINES := false


static func touch() -> bool:
    if OS.has_feature("mobile") or OS.has_feature("Android") or OS.has_feature("iOS"):
        return true
    return "--touch" in OS.get_cmdline_args()
