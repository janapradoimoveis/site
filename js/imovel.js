/* Galeria e botão de compartilhar da página de cada imóvel */
(function () {
  const g = document.getElementById("galeria");
  if (!g) return;
  const fotos = JSON.parse(g.dataset.fotos);
  const img = document.getElementById("g-img"), c = document.getElementById("g-c"), t = document.getElementById("g-t");
  let i = 0;
  function show(k) {
    i = (k + fotos.length) % fotos.length;
    img.src = fotos[i].g;
    c.textContent = (i + 1) + " / " + fotos.length;
    t.querySelectorAll("img").forEach((x, n) => x.classList.toggle("on", n === i));
    const on = t.querySelector("img.on");
    if (on) on.scrollIntoView({ block: "nearest", inline: "center" });
  }
  document.getElementById("g-p").onclick = () => show(i - 1);
  document.getElementById("g-n").onclick = () => show(i + 1);
  t.onclick = e => { if (e.target.dataset.k) show(+e.target.dataset.k); };
  document.addEventListener("keydown", e => { if (e.key === "ArrowRight") show(i + 1); if (e.key === "ArrowLeft") show(i - 1); });
  let x0 = null;
  img.addEventListener("touchstart", e => { x0 = e.touches[0].clientX; }, { passive: true });
  img.addEventListener("touchend", e => { if (x0 === null) return; const d = e.changedTouches[0].clientX - x0; if (Math.abs(d) > 40) show(i + (d < 0 ? 1 : -1)); x0 = null; });
  if (fotos.length < 2) { document.getElementById("g-p").style.display = "none"; document.getElementById("g-n").style.display = "none"; }

  const s = document.getElementById("share");
  if (s) s.onclick = () => {
    const url = s.dataset.url;
    if (navigator.share) navigator.share({ title: s.dataset.t, url });
    else { navigator.clipboard.writeText(url); s.textContent = "Link copiado!"; }
  };
})();
