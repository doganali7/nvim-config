; extends

; The text between the {{ ... }} actions is HTML. Combined, so an element that
; spans several actions is parsed as one document.
((text) @injection.content
  (#set! injection.language "html")
  (#set! injection.combined))
