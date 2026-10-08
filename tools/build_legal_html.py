"""Turns assets/legal/*.md into web pages under legal/web/.

The app and the website therefore always show the same words: there is one
source for each document, and this script only changes how it looks.

Run from the project root:
    python tools/build_legal_html.py

Upload legal/web/ to your site so that the Privacy Policy has a public
address. Google Play will not publish the app without one, and the
account-deletion page must work for someone who has already uninstalled.
"""
import html
import os
import re

HEADING = re.compile(r'^(#{1,3})\s+(.*)$')
BULLET = re.compile(r'^[-*]\s+(.*)$')
NUMBERED = re.compile(r'^(\d+)\.\s+(.*)$')
QUOTE = re.compile(r'^>\s?(.*)$')
DIVIDER = re.compile(r'^\|[\s:|-]+\|$')
LINK = re.compile(r'\[([^\]]*)\]\(([^)]*)\)')
AUTOLINK = re.compile(r'<((?:https?|mailto):[^>]*)>')
BOLD = re.compile(r'\*\*(.+?)\*\*')


def inline(text):
    """Markdown inline syntax to HTML, escaping everything else first."""
    # Pull links out before escaping, so their punctuation survives.
    found = []

    def stash(markup):
        found.append(markup)
        return f'\x00{len(found) - 1}\x00'

    text = AUTOLINK.sub(
        lambda m: stash(f'<a href="{html.escape(m.group(1), quote=True)}">'
                        f'{html.escape(m.group(1))}</a>'), text)
    text = LINK.sub(
        lambda m: stash(f'<a href="{html.escape(m.group(2), quote=True)}">'
                        f'{html.escape(m.group(1))}</a>'), text)
    out = html.escape(text)
    out = BOLD.sub(lambda m: f'<strong>{m.group(1)}</strong>', out)
    return re.sub(r'\x00(\d+)\x00', lambda m: found[int(m.group(1))], out)


def cells(line):
    t = line.strip().strip('|')
    return [c.strip() for c in t.split('|')]


def to_html(md):
    lines = md.replace('\r\n', '\n').split('\n')
    out, para, i = [], [], 0

    def flush():
        if para:
            out.append(f'<p>{inline(" ".join(para).strip())}</p>')
            para.clear()

    def close_list(tag):
        if out and out[-1] == f'<OPEN{tag}>':
            out.pop()
        elif f'<OPEN{tag}>' in out:
            out.append(f'</{tag}>')

    open_list = None
    while i < len(lines):
        raw = lines[i]
        line = raw.strip()
        if not line:
            flush()
            if open_list:
                out.append(f'</{open_list}>')
                open_list = None
            i += 1
            continue

        if line.startswith('|') and i + 1 < len(lines) and DIVIDER.match(lines[i + 1].strip()):
            flush()
            header = cells(line)
            rows, j = [], i + 2
            while j < len(lines) and lines[j].strip().startswith('|'):
                rows.append(cells(lines[j].strip()))
                j += 1
            head = ''.join(f'<th>{inline(c)}</th>' for c in header)
            body = ''.join(
                '<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in r) + '</tr>'
                for r in rows)
            out.append(f'<table><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>')
            i = j
            continue

        m = HEADING.match(line)
        if m:
            flush()
            if open_list:
                out.append(f'</{open_list}>')
                open_list = None
            level = len(m.group(1))
            out.append(f'<h{level}>{inline(m.group(2).strip())}</h{level}>')
            i += 1
            continue

        m = QUOTE.match(line)
        if m:
            flush()
            buf, j = [m.group(1).strip()], i + 1
            while j < len(lines) and QUOTE.match(lines[j].strip()):
                buf.append(QUOTE.match(lines[j].strip()).group(1).strip())
                j += 1
            out.append(f'<blockquote>{inline(" ".join(buf).strip())}</blockquote>')
            i = j
            continue

        b, n = BULLET.match(line), NUMBERED.match(line)
        if b or n:
            flush()
            want = 'ul' if b else 'ol'
            if open_list and open_list != want:
                out.append(f'</{open_list}>')
                open_list = None
            if not open_list:
                out.append(f'<{want}>')
                open_list = want
            buf = [b.group(1) if b else n.group(2)]
            j = i + 1
            while j < len(lines):
                nxt = lines[j]
                nt = nxt.strip()
                if not (nxt.startswith(' ') and nt
                        and not BULLET.match(nt) and not NUMBERED.match(nt)):
                    break
                buf.append(nt)
                j += 1
            out.append(f'<li>{inline(" ".join(buf).strip())}</li>')
            i = j
            continue

        para.append(line)
        i += 1

    flush()
    if open_list:
        out.append(f'</{open_list}>')
    return '\n'.join(out)


PAGE = """<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} — Gaadi Kab?</title>
<meta name="description" content="{title} for the Gaadi Kab? app by Ibtidaa Tech.">
<link rel="icon" type="image/png" href="icon.png">
<style>
  :root {{ --green:#0B6E4F; --ink:#16241f; --muted:#5b6b64; --line:#d8e0dc;
           --bg:#ffffff; --panel:#f3f6f4; }}
  @media (prefers-color-scheme: dark) {{
    :root {{ --ink:#e8efeb; --muted:#a3b3ac; --line:#2c3a34; --bg:#111815;
             --panel:#1a2420; --green:#5fc3a0; }}
  }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; background:var(--bg); color:var(--ink);
    font:16px/1.65 system-ui,-apple-system,"Segoe UI",Roboto,"Noto Sans Devanagari",sans-serif; }}
  header {{ background:var(--green); color:#fff; padding:20px 16px; }}
  header a {{ color:#fff; }}
  .wrap {{ max-width:760px; margin:0 auto; padding:0 16px 64px; }}
  header .wrap {{ padding-bottom:0; }}
  .brand {{ font-weight:700; font-size:18px; letter-spacing:.2px; }}
  nav {{ margin-top:10px; font-size:14px; }}
  nav a {{ margin-right:14px; text-decoration:none; opacity:.92; }}
  nav a:hover {{ text-decoration:underline; }}
  h1 {{ font-size:28px; line-height:1.25; margin:28px 0 8px; }}
  h2 {{ font-size:21px; margin:32px 0 8px; padding-top:8px;
        border-top:1px solid var(--line); }}
  h3 {{ font-size:17px; margin:22px 0 6px; }}
  p, li {{ margin:0 0 10px; }}
  ul, ol {{ padding-left:22px; margin:0 0 14px; }}
  a {{ color:var(--green); }}
  strong {{ font-weight:700; }}
  blockquote {{ margin:0 0 14px; padding:10px 14px; background:var(--panel);
    border-left:3px solid var(--green); color:var(--muted); font-size:14px; }}
  table {{ border-collapse:collapse; width:100%; margin:0 0 16px; font-size:14px;
    display:block; overflow-x:auto; }}
  th, td {{ border:1px solid var(--line); padding:8px 10px; text-align:left;
    vertical-align:top; }}
  th {{ background:var(--panel); }}
  footer {{ border-top:1px solid var(--line); margin-top:40px; padding-top:16px;
    color:var(--muted); font-size:14px; }}
</style>
</head>
<body>
<header><div class="wrap">
  <div class="brand">Gaadi Kab? · Ibtidaa Tech</div>
  <nav>
    <a href="privacy.html">Privacy Policy</a>
    <a href="terms.html">Terms</a>
    <a href="delete-account.html">Delete my account</a>
  </nav>
</div></header>
<main class="wrap">
{body}
<footer>
  <p>Ibtidaa Tech · <a href="mailto:ibtidaatech@gmail.com">ibtidaatech@gmail.com</a></p>
</footer>
</main>
</body>
</html>
"""

DELETE_BODY = """<h1>Delete your Gaadi Kab? account</h1>
<p>You can delete your Gaadi Kab? account and its data at any time. There are
two ways, and both are free.</p>

<h2>In the app (fastest)</h2>
<ol>
<li>Open <strong>Gaadi Kab?</strong>.</li>
<li>Tap the <strong>⋮</strong> menu at the top right.</li>
<li>Tap <strong>Delete my account</strong> and confirm.</li>
</ol>
<p>Your data is removed straight away.</p>

<h2>By email (if you have uninstalled the app)</h2>
<p>Send an email to
<a href="mailto:ibtidaatech@gmail.com?subject=Delete%20my%20account">ibtidaatech@gmail.com</a>
<strong>from the email address you signed in with</strong>, with the subject
<em>Delete my account</em>. We will complete the deletion within 30 days and
reply to confirm. We may ask one question to check it is really you, so that
nobody else can delete your account.</p>

<h2>What is deleted</h2>
<ul>
<li>Your driver profile, including your name and vehicle details.</li>
<li>Your mobile number.</li>
<li>Every trip you posted, and the day-to-day status on those trips.</li>
<li>Your own traveller reports, "I'll join" entries and fare reports.</li>
</ul>

<h2>What may remain for a while</h2>
<ul>
<li>A record that you accepted our Terms and Privacy Policy, kept for up to
3 years, because it is the proof that you agreed.</li>
<li>Automatic database backups, which clear on our provider's own cycle.</li>
<li>Anything we must keep by law, or to deal with an open complaint or
dispute.</li>
</ul>
<p>Our <a href="privacy.html">Privacy Policy</a> explains all of this in full.</p>
"""

INDEX_BODY = """<h1>Gaadi Kab? — legal</h1>
<p>Gaadi Kab? is a notice board for local shared transport, made by
Ibtidaa Tech. Drivers post their own timings and fares; travellers read them.</p>
<ul>
<li><a href="privacy.html">Privacy Policy</a></li>
<li><a href="terms.html">Terms and Conditions</a></li>
<li><a href="delete-account.html">Delete my account</a></li>
</ul>
<p>Questions or complaints:
<a href="mailto:ibtidaatech@gmail.com">ibtidaatech@gmail.com</a></p>
"""


def main(root):
    src = os.path.join(root, 'assets', 'legal')
    dst = os.path.join(root, 'legal', 'web')
    os.makedirs(dst, exist_ok=True)

    pages = [
        ('privacy-v1-en.md', 'privacy.html', 'Privacy Policy', 'en'),
        ('privacy-v1-hi.md', 'privacy-hi.html', 'निजता नीति', 'hi'),
        ('terms-v1-en.md', 'terms.html', 'Terms and Conditions', 'en'),
        ('terms-v1-hi.md', 'terms-hi.html', 'नियम एवं शर्तें', 'hi'),
    ]
    for name, out_name, title, lang in pages:
        md = open(os.path.join(src, name), encoding='utf-8').read()
        other = out_name.replace('-hi', '') if lang == 'hi' else out_name.replace('.html', '-hi.html')
        switch = ('English' if lang == 'hi' else 'हिंदी')
        body = f'<p><a href="{other}">{switch}</a></p>\n' + to_html(md)
        page = PAGE.format(lang=lang, title=title, body=body)
        with open(os.path.join(dst, out_name), 'w', encoding='utf-8') as f:
            f.write(page)
        print(f'  legal/web/{out_name}  ({len(page)} bytes)')

    for out_name, title, body in [
        ('delete-account.html', 'Delete my account', DELETE_BODY),
        ('index.html', 'Legal', INDEX_BODY),
    ]:
        page = PAGE.format(lang='en', title=title, body=body)
        with open(os.path.join(dst, out_name), 'w', encoding='utf-8') as f:
            f.write(page)
        print(f'  legal/web/{out_name}  ({len(page)} bytes)')

    # The favicon for these pages, copied from the generated web icon.
    icon_src = os.path.join(root, 'web', 'icons', 'Icon-192.png')
    if os.path.exists(icon_src):
        with open(icon_src, 'rb') as a, open(os.path.join(dst, 'icon.png'), 'wb') as b:
            b.write(a.read())
        print('  legal/web/icon.png')


if __name__ == '__main__':
    main(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
