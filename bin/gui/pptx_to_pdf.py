#!/bin/python3
"""
Convert a PowerPoint deck to PDF, optionally adding a diagonal
"PRELIMINARY DRAFT - NOT FOR DISTRIBUTION" watermark to every slide first.
The source .pptx file is never modified.

Usage:
    python3 pptx_to_pdf.py --input <source.pptx> --output <result.pdf>
    python3 pptx_to_pdf.py --input <source.pptx> --output <result.pdf> --watermark

Requires LibreOffice ("soffice") to be installed and on PATH.
"""
import argparse
import math
import os
import subprocess
import sys
import tempfile

from pptx import Presentation
from pptx.oxml.ns import qn
from pptx.util import Emu
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from lxml import etree

# Watermark appearance (edit these to change text, color, or opacity)
WATERMARK_TEXT = "PRELIMINARY DRAFT - NOT FOR DISTRIBUTION"
FONT_SIZE = 5400   # hundredths of a point -> 54pt
OPACITY = "32000"  # 0-100000 -> 32%
COLOR = "E8425F"   # deck accent red
BOX_HEIGHT = 1000000  # EMU


def add_watermark(input_path: str, watermarked_path: str) -> None:
    """Write a copy of input_path with a diagonal watermark on every slide."""
    prs = Presentation(input_path)

    slide_w = prs.slide_width
    slide_h = prs.slide_height
    diagonal = int(math.hypot(slide_w, slide_h))
    # angle of the diagonal, so the watermark runs bottom-left -> top-right
    angle_deg = math.degrees(math.atan(slide_h / slide_w))

    for slide in prs.slides:
        left = int((slide_w - diagonal) / 2)
        top = int((slide_h - BOX_HEIGHT) / 2)

        textbox = slide.shapes.add_textbox(Emu(left), Emu(top), Emu(diagonal), Emu(BOX_HEIGHT))
        textbox.rotation = -angle_deg

        text_frame = textbox.text_frame
        text_frame.word_wrap = False
        text_frame.margin_left = 0
        text_frame.margin_right = 0
        text_frame.margin_top = 0
        text_frame.margin_bottom = 0
        text_frame.vertical_anchor = MSO_ANCHOR.MIDDLE

        paragraph = text_frame.paragraphs[0]
        paragraph.alignment = PP_ALIGN.CENTER
        run = paragraph.add_run()
        run.text = WATERMARK_TEXT

        run_props = run._r.get_or_add_rPr()
        run_props.set('sz', str(FONT_SIZE))
        run_props.set('b', '1')

        solid_fill = etree.SubElement(run_props, qn('a:solidFill'))
        color = etree.SubElement(solid_fill, qn('a:srgbClr'))
        color.set('val', COLOR)
        alpha = etree.SubElement(color, qn('a:alpha'))
        alpha.set('val', OPACITY)
        latin_font = etree.SubElement(run_props, qn('a:latin'))
        latin_font.set('typeface', 'Calibri')

    prs.save(watermarked_path)


def convert_to_pdf(pptx_path: str, pdf_output_path: str) -> None:
    """Convert pptx_path to PDF using LibreOffice, then move the result to pdf_output_path."""
    out_dir = os.path.dirname(os.path.abspath(pdf_output_path)) or "."
    result = subprocess.run(
        ["soffice", "--headless", "--convert-to", "pdf", "--outdir", out_dir, pptx_path],
        capture_output=True, text=True,
    )
    if result.returncode != 0:
        print(result.stdout)
        print(result.stderr, file=sys.stderr)
        raise RuntimeError("soffice conversion failed")

    # soffice names the output after the input file, e.g. foo.pptx -> foo.pdf
    generated_pdf = os.path.join(out_dir, os.path.splitext(os.path.basename(pptx_path))[0] + ".pdf")
    if not os.path.exists(generated_pdf):
        raise RuntimeError(f"Expected PDF not found after conversion: {generated_pdf}")

    if os.path.abspath(generated_pdf) != os.path.abspath(pdf_output_path):
        os.replace(generated_pdf, pdf_output_path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Convert a PPTX deck to PDF, with an optional draft watermark.")
    parser.add_argument("--input", required=True, help="Path to the source .pptx file")
    parser.add_argument("--output", required=True, help="Path to write the final .pdf file")
    parser.add_argument("--watermark", action="store_true",
                         help="Add a diagonal 'PRELIMINARY DRAFT - NOT FOR DISTRIBUTION' watermark to every slide")
    args = parser.parse_args()

    if args.watermark:
        with tempfile.TemporaryDirectory() as tmp_dir:
            watermarked_pptx = os.path.join(tmp_dir, "watermarked.pptx")
            add_watermark(args.input, watermarked_pptx)
            convert_to_pdf(watermarked_pptx, args.output)
    else:
        convert_to_pdf(args.input, args.output)

    print(f"Saved: {args.output}")
