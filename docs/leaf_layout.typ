// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
#set document(
  title: [
    Спецификация "Немного-заколдованного" (LEAF) Формата
    Исполняемых Файлов
  ],

  author: "Alexey Tolstopyatov<atolstopyatov2017@vk.com>",
  date: auto,
)
// ???
#text[
  #align(center)[
    #title()
    #line()
    2.0
  ]
]

// Declare page view settings:
// Paper: A4
// Fields: Normal
// Content: Times New Roman 14pt
#set page(
  paper: "a4",
  margin: (x: 2.0cm, y: 2.0cm),
  numbering: "1",
  header: context [
    #set par(leading: 0.6em)
    #set text(size: 12pt, fill: luma(140), font: "Times New Roman") 
    #align(left)[
      // че 
    ]
  ],
  
  footer: context [
    #set par(leading: 0.65em)
    #set text(size: 12pt, fill: luma(140))
    #align(center)[
      #counter(page).display()
    ]
  ],
)
// Code blocks and inline code will be Fira Code 12pt
// Padding size between strings: 0.65em
#set text(font: "Times New Roman", size: 14pt)
#show raw: it => {
  set text(font: "Fira Mono", size: 10pt)
  it
}

#let first-par-after-heading = counter("first-par")
#first-par-after-heading.update(1) // ?
#show heading: it => {
  first-par-after-heading.update(1)
  pad(1.5em)[#it]
}
#show raw.where(block: true): it => {
  set par(leading: 0.65em)
  block(
    //fill: luma(245),
    //stroke: 0.5pt + luma(200),
    inset: 8pt,
    radius: 2pt,
    it,
  )
}
#set text(lang: "ru")

// This manual uses ASCII codes in the raw blocks
// Thats why i stay it here
// ┬ ┴ ┼
// Issue: first-line-indent works bad. (not all paragrahs will get an line indent)
#set par(leading: 1.0em, justify: true, first-line-indent: (amount: 1.25cm, all: true))
// The table of contents
#outline(title: [Содержание], depth: 3)
#pagebreak()

#include "src/0_intro.typ"
#pagebreak()

#include "src/1_file_header.typ"
#include "src/1_load_header.typ"
#include "src/1_link_header.typ"
#include "src/2_section_header.typ"
#include "src/2_relocs.typ"