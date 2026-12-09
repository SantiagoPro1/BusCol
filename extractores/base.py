"""Extractor ético base: respeta robots.txt, Crawl-delay, se identifica y no satura sitios."""
from __future__ import annotations

import time
import urllib.robotparser
from urllib.parse import urlparse

import requests

UA = "FarmaciasERP-Observatorio/1.0 (proyecto academico TDL; sin fines comerciales)"


class ExtractorEtico:
    """Cliente HTTP respetuoso de robots.txt, frecuencia mínima y backoff exponencial."""

    def __init__(self, pausa: float = 1.5, user_agent: str = UA):
        self.pausa = pausa
        self.user_agent = user_agent
        self.robots: dict[str, urllib.robotparser.RobotFileParser] = {}
        self.ultimo: dict[str, float] = {}
        self.sesion = requests.Session()
        self.sesion.headers["User-Agent"] = self.user_agent

    def _reglas(self, url: str) -> urllib.robotparser.RobotFileParser | None:
        p = urlparse(url)
        base = f"{p.scheme}://{p.netloc}"
        if base not in self.robots:
            rp = urllib.robotparser.RobotFileParser(base + "/robots.txt")
            try:
                rp.read()
            except Exception:
                return None
            self.robots[base] = rp
        return self.robots[base]

    def get(self, url: str, intentos: int = 3, respetar_robots: bool = True) -> requests.Response:
        """Ejecuta GET respetando robots.txt, pausa por dominio y reintentos con espera exponencial."""
        reglas = self._reglas(url) if respetar_robots else None
        if reglas is not None and not reglas.can_fetch(self.user_agent, url):
            raise PermissionError(f"robots.txt no permite {url}")

        dominio = urlparse(url).netloc
        crawl_delay = reglas.crawl_delay(self.user_agent) if reglas is not None else None
        pausa = max(self.pausa, float(crawl_delay or 0))
        espera = pausa - (time.time() - self.ultimo.get(dominio, 0.0))
        if espera > 0:
            time.sleep(espera)

        for i in range(intentos):
            r = self.sesion.get(url, timeout=30)
            self.ultimo[dominio] = time.time()
            if r.status_code == 429 or r.status_code >= 500:
                time.sleep(pausa * (2**i))
                continue
            r.raise_for_status()
            return r

        raise RuntimeError(f"Sin respuesta valida de {url} tras {intentos} intentos")
