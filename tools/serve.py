#!/usr/bin/env python3
"""Lokale Vorschau von public/ mit Adressen ohne .html (wie auf dem Server).

    python tools/serve.py          # danach http://localhost:8000 im Browser öffnen
    python tools/serve.py 8080     # anderer Port

Nötig, weil die Links ohne .html per Doppelklick (file://) nicht funktionieren.
Das Kontaktformular (PHP) läuft lokal nicht. Nur Standardbibliothek.
"""
from __future__ import annotations

import http.server
import sys
from functools import partial
from pathlib import Path

PUBLIC = Path(__file__).resolve().parent.parent / "public"
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import BASE_PATH  # noqa: E402  Unterpfad wie auf dem Server, z. B. /kniffbit


class Handler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        if BASE_PATH:
            if self.path in ("/", BASE_PATH):
                self.send_response(302)
                self.send_header("Location", BASE_PATH + "/")
                self.end_headers()
                return None
            if self.path.startswith(BASE_PATH + "/"):
                self.path = self.path[len(BASE_PATH):]
        path, _, query = self.path.partition("?")
        path = path.split("#")[0]
        if path != "/" and not path.endswith("/") and "." not in path.rsplit("/", 1)[-1]:
            if (PUBLIC / (path.lstrip("/") + ".html")).is_file():
                self.path = path + ".html" + ("?" + query if query else "")
            else:
                self.path = "/404.html"
        return super().send_head()


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), partial(Handler, directory=str(PUBLIC)))
    print(f"Vorschau: http://localhost:{port}{BASE_PATH}/  (Beenden mit Strg+C)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
