#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 2,
  lang: "es",
  region: "PE",
  font: ("Times New Roman", "Libertinus Serif"),
  fontsize: 9.5pt,
  title-size: 17pt,
  subtitle-size: 10.5pt,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: ("Consolas", "DejaVu Sans Mono"),
  linestretch: 0.88,
  sectionnumbering: "I.A.1.",
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  lof: false,
  lof-title: none,
  lot: false,
  lot-title: none,
  doc,
) = {
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()

  set text(
    font: ("Times New Roman", "Libertinus Serif"),
    lang: lang,
    region: region,
    size: fontsize,
  )
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont, size: 8pt) if codefont != none

  set par(
    justify: true,
    leading: 0.55em,
    spacing: 0.55em,
    first-line-indent: 1em,
  )

  // Numeracion IEEE: I., A., 1)
  set heading(numbering: (..nums) => {
    let levels = nums.pos()
    if levels.len() == 1 {
      numbering("I.", levels.at(0))
    } else if levels.len() == 2 {
      numbering("A.", levels.at(1))
    } else if levels.len() == 3 {
      numbering("1)", levels.at(2))
    }
  })

  show heading.where(level: 1): it => {
    set align(center)
    set par(first-line-indent: 0pt)
    set text(size: 10pt, weight: "regular")
    block(above: 1.15em, below: 0.65em, sticky: true)[
      #if it.numbering != none {
        counter(heading).display(it.numbering)
        h(0.45em)
      }
      #smallcaps(it.body)
    ]
  }

  show heading.where(level: 2): it => {
    set align(left)
    set par(first-line-indent: 0pt)
    set text(size: 9.5pt, weight: "regular", style: "italic")
    block(above: 0.9em, below: 0.45em, sticky: true)[
      #if it.numbering != none {
        counter(heading).display(it.numbering)
        h(0.4em)
      }
      #it.body
    ]
  }

  show heading.where(level: 3): it => {
    set align(left)
    set par(first-line-indent: 0pt)
    set text(size: 9pt, weight: "regular", style: "italic")
    block(above: 0.7em, below: 0.35em, sticky: true)[
      #if it.numbering != none {
        counter(heading).display(it.numbering)
        h(0.35em)
      }
      #it.body
    ]
  }

  // Figuras y tablas IEEE a ancho completo (2 columnas)
  show figure.where(kind: "quarto-float-tbl"): set figure(placement: top, scope: "parent")
  show figure.where(kind: "quarto-float-tbl"): set figure.caption(position: top)
  show figure.where(kind: "quarto-float-tbl"): it => {
    set par(first-line-indent: 0pt, justify: false)
    set text(size: 7.4pt)
    it
  }

  show figure.where(kind: "quarto-float-fig"): set figure(placement: top, scope: "parent")
  show figure.where(kind: "quarto-float-fig"): set figure.caption(position: bottom)
  show figure.where(kind: "quarto-float-fig"): it => {
    set par(first-line-indent: 0pt)
    it
  }

  show figure.caption: it => {
    set par(first-line-indent: 0pt, leading: 0.48em)
    set text(size: 8pt)
    it
  }

  // Estilo de tablas tipo booktabs compacto para IEEE
  set table(
    inset: (x: 3.5pt, y: 3pt),
    stroke: none,
  )

  // Estilo de bibliografia IEEE compacta
  show bibliography: it => {
    set text(size: 8pt)
    set par(leading: 0.48em, spacing: 0.42em, first-line-indent: 0pt, justify: true)
    it
  }

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none

  // Encabezado IEEE a ancho completo (titulo + 3 autores)
  let has-title-block = title != none or (authors != none and authors != ())
  if has-title-block {
    place(
      top,
      float: true,
      scope: "parent",
      clearance: 5mm,
      block(below: 0.4em, width: 100%)[
        #set par(first-line-indent: 0pt, justify: false)
        #if title != none {
          align(center, block(inset: (x: 0.6cm, y: 0.2cm))[
            #set par(leading: 0.58em)
            #text(size: title-size, weight: "bold")[#title]
          ])
        }

        #if authors != none and authors != () {
          v(0.35em)
          let count = authors.len()
          let ncols = calc.min(count, 3)
          grid(
            columns: (1fr,) * ncols,
            column-gutter: 8pt,
            row-gutter: 1em,
            ..authors.map(author =>
              align(center)[
                #set par(leading: 0.48em)
                #text(size: 10pt)[#author.name] \
                #text(size: 8.5pt, style: "italic")[#author.affiliation] \
                #text(size: 7.8pt, font: ("Consolas", "DejaVu Sans Mono"))[#author.email]
              ]
            )
          )
        }
      ]
    )
  }

  // Resumen y Palabras clave al inicio de la primera columna (estilo IEEEtran)
  if abstract != none {
    block(above: 0.2em, below: 0.65em)[
      #set par(first-line-indent: 0pt, leading: 0.52em, justify: true)
      #text(size: 8.8pt, weight: "bold", style: "italic")[#(abstract-title)—]#text(size: 8.8pt, weight: "semibold")[#abstract]
    ]
  }

  if keywords != none and keywords != () {
    block(above: 0.2em, below: 0.85em)[
      #set par(first-line-indent: 0pt, leading: 0.52em, justify: true)
      #text(size: 8.8pt, weight: "bold", style: "italic")[Palabras clave—]#text(size: 8.8pt, style: "italic")[#keywords.join(", ").]
    ]
  }

  doc
}
