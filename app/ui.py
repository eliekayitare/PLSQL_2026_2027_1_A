"""Shared look of the app: the blue and orange accents, page titles with a plain description, and source notes that name the data instead of the database views."""

import html

import streamlit as st

BLUE, ORANGE = '#257de0', '#f47230'

CSS = f"""
<style>
.block-container {{padding-top: 2.2rem; max-width: 1150px;}}
h1, h2, h3 {{letter-spacing: -0.01em;}}
.page-title {{font-size: 1.9rem; font-weight: 700; margin: 0;}}
.page-title::after {{content: ''; display: block; width: 44px; height: 4px; border-radius: 2px;
                     background: {ORANGE}; margin-top: 0.35rem;}}
.page-intro {{color: #555; font-size: 1.02rem; margin: 0.6rem 0 1.4rem 0; max-width: 820px;}}
.source-note {{color: #777; font-size: 0.82rem; margin-top: -0.4rem; margin-bottom: 1.2rem;}}
.pill {{display: inline-block; padding: 0.15rem 0.7rem; border-radius: 999px; font-size: 0.85rem;
        font-weight: 600; color: #fff; background: {ORANGE}; vertical-align: middle;}}
.pill.blue {{background: {BLUE};}}
.who {{color: #555; font-size: 0.95rem;}}
.alert-line {{padding: 0.45rem 0; border-bottom: 1px solid #eee; font-size: 0.95rem;}}
.alert-line .dot {{color: {ORANGE}; font-size: 1.1rem; margin-right: 0.4rem;}}
.alert-line .when {{color: #777; font-size: 0.85rem; margin-left: 0.4rem;}}
.chat {{display: flex; flex-direction: column; gap: 0.9rem; margin-bottom: 1rem;}}
.bubble {{max-width: 78%; padding: 0.75rem 1rem; border-radius: 18px; line-height: 1.5; font-size: 0.98rem;}}
.bubble.q {{align-self: flex-start; background: #f1f2f4; color: #191919; border-bottom-left-radius: 6px;}}
.bubble.a {{align-self: flex-end; background: {BLUE}; color: #fff; border-bottom-right-radius: 6px;}}
.bubble.a.warn {{background: {ORANGE};}}
.bubble .src {{display: block; margin-top: 0.45rem; font-size: 0.8rem; opacity: 0.85;}}
.chat-label {{font-size: 0.78rem; color: #888; margin-bottom: -0.6rem;}}
.chat-label.a {{align-self: flex-end;}}
[data-testid="stChatInput"] textarea {{min-height: 64px;}}
</style>
"""


def apply_style():
    st.markdown(CSS, unsafe_allow_html=True)


def header(title, intro):
    st.markdown(f'<p class="page-title">{html.escape(title)}</p><p class="page-intro">{intro}</p>',
                unsafe_allow_html=True)


def source(text, view):
    st.markdown(f'<p class="source-note">Source: {text} (view: {view})</p>', unsafe_allow_html=True)


FAOSTAT = "FAOSTAT crop and livestock data for Rwanda, 1961 to 2024"
FORECAST = "Almanac's forecast for next year, based on past trends"
