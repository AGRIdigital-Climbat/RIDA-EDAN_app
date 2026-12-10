"""
Servidor estatico para la web EDAN, sin caché.

`python -m http.server` no manda Cache-Control, así que el navegador guarda el
index.html y sirve después un bundle viejo: la app queda apuntando a un destino
anterior y parece colgada. Acá cada respuesta va con no-store.

Uso: python servir.py [puerto] [directorio]
"""

import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

PUERTO = int(sys.argv[1]) if len(sys.argv) > 1 else 5173
DIRECTORIO = sys.argv[2] if len(sys.argv) > 2 else "dist"


class SinCache(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        super().end_headers()

    def log_message(self, formato, *args):
        pass  # silencio: el log lo maneja el guardian


if __name__ == "__main__":
    manejador = partial(SinCache, directory=DIRECTORIO)
    servidor = ThreadingHTTPServer(("0.0.0.0", PUERTO), manejador)
    print(f"EDAN en http://localhost:{PUERTO}  (directorio: {DIRECTORIO}, sin cache)")
    servidor.serve_forever()
