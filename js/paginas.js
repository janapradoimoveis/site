/* Cabeçalho, rodapé e WhatsApp das páginas internas.
   Se mudar o WhatsApp, e-mail ou CRECI, mude aqui E no CONFIG do index.html. */
const CONFIG = {
  whatsapp: "5549991544122",
  email: "janaina.prado@gralhavendas.com.br",
  creci: "CRECI-SC 77213-F",
  instagram: "https://www.instagram.com/janainapradocorretoradeimoveis/"
};
const waLink = txt => `https://wa.me/${CONFIG.whatsapp}?text=${encodeURIComponent(txt)}`;
const aqui = location.pathname.split("/").pop() || "index.html";

document.getElementById("cab").outerHTML = `
<header class="top">
  <div class="wrap">
    <a class="brand" href="index.html" aria-label="Jana Prado Imóveis — início"><span class="logo"><svg class="simb" viewBox="0 0 100 100" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M29 86V44a21 21 0 0 1 42 0v42" stroke-width="2.6"/><path d="M34 86V44a16 16 0 0 1 32 0v42" stroke-width="1.1"/><path d="M34 44h32" stroke-width="1.2"/><path d="M45 44a5 5 0 0 1 10 0" stroke-width="1.1"/><path d="M54.3 41.5l9.6-5.5M52.5 39.7l5.5-9.6M50 39V28M47.5 39.7l-5.5-9.6M45.7 41.5l-9.6-5.5" stroke-width="1"/><path d="M34 65h32" stroke-width="1.1"/><path d="M43 65a7 7 0 0 1 14 0" stroke-width="1.4"/><path d="M36 71.5q5-3 10 0t10 0 10 0M34 78q5-3 10 0t10 0 10 0" stroke-width="1.3"/><path d="M24 86h52" stroke-width="1.9"/><path d="M28 90.5h44" stroke-width="1"/></svg><span class="lg-t"><b>JANA PRADO</b><small>IMÓVEIS</small></span></span></a>
    <nav class="menu" id="menu">
      <a href="index.html#imoveis">Comprar</a>
      <a href="index.html#oportunidades">Oportunidades</a>
      <a href="index.html#pauta">Pauta Gralha</a>
      <a href="bairros.html"${aqui.startsWith("bairro") ? ' class="on"' : ""}>Bairros</a>
      <a href="blog.html"${aqui.startsWith("blog") ? ' class="on"' : ""}>Blog</a>
      <a href="index.html#sobre">Sobre Jana Prado</a>
      <a href="index.html#contato">Contato</a>
    </nav>
    <button class="burger" id="burger" aria-label="Abrir menu">☰</button>
  </div>
</header>`;

document.getElementById("rod").outerHTML = `
<footer>
  <div class="wrap">
    <div class="row1">
      <a href="index.html"><span class="logo v"><svg class="simb" viewBox="0 0 100 100" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M29 86V44a21 21 0 0 1 42 0v42" stroke-width="2.6"/><path d="M34 86V44a16 16 0 0 1 32 0v42" stroke-width="1.1"/><path d="M34 44h32" stroke-width="1.2"/><path d="M45 44a5 5 0 0 1 10 0" stroke-width="1.1"/><path d="M54.3 41.5l9.6-5.5M52.5 39.7l5.5-9.6M50 39V28M47.5 39.7l-5.5-9.6M45.7 41.5l-9.6-5.5" stroke-width="1"/><path d="M34 65h32" stroke-width="1.1"/><path d="M43 65a7 7 0 0 1 14 0" stroke-width="1.4"/><path d="M36 71.5q5-3 10 0t10 0 10 0M34 78q5-3 10 0t10 0 10 0" stroke-width="1.3"/><path d="M24 86h52" stroke-width="1.9"/><path d="M28 90.5h44" stroke-width="1"/></svg><span class="lg-t"><b>JANA PRADO</b><small>IMÓVEIS</small></span></span></a>
      <nav><a href="index.html#imoveis">Comprar</a><a href="bairros.html">Bairros</a><a href="blog.html">Blog</a><a href="index.html#sobre">Sobre Jana Prado</a><a href="index.html#contato">Contato</a><a class="ig" href="${CONFIG.instagram}" target="_blank" rel="noopener" aria-label="Instagram"><svg viewBox="0 0 24 24"><rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.5" cy="6.5" r=".6"/></svg></a></nav>
    </div>
    <div class="legal">
      <span>© ${new Date().getFullYear()} Jana Prado Imóveis · Corretora de Imóveis · Gralha Imóveis · ${CONFIG.creci}</span>
      <span><a href="politica-de-privacidade.html">Política de privacidade</a> · <a href="termos-de-uso.html">Termos de uso</a></span>
    </div>
  </div>
</footer>
<a class="wa" href="${waLink("Olá, Jana! Vim pelo seu site e gostaria de atendimento.")}" target="_blank" rel="noopener" aria-label="Falar no WhatsApp">
  <svg viewBox="0 0 32 32"><path d="M16 3C8.8 3 3 8.7 3 15.8c0 2.5.7 4.9 2 7L3 29l6.4-2a13.1 13.1 0 006.6 1.7c7.2 0 13-5.7 13-12.8S23.2 3 16 3zm0 23.4c-2.1 0-4.1-.6-5.9-1.7l-.4-.2-3.8 1.2 1.2-3.7-.3-.4a10.4 10.4 0 01-1.7-5.8C5.1 10 10 5.3 16 5.3S26.9 10 26.9 15.8 22 26.4 16 26.4zm6-7.8c-.3-.2-1.9-.9-2.2-1-.3-.1-.5-.2-.7.2-.2.3-.8 1-1 1.2-.2.2-.4.2-.7.1a8.7 8.7 0 01-4.3-3.7c-.3-.6.3-.5.9-1.7.1-.2 0-.4 0-.5l-1-2.4c-.3-.6-.5-.5-.7-.5h-.6c-.2 0-.5.1-.8.4-.3.3-1 1-1 2.5s1.1 2.9 1.2 3.1c.2.2 2.1 3.2 5.1 4.5 1.9.8 2.6.9 3.6.7.6-.1 1.9-.8 2.1-1.5.3-.7.3-1.4.2-1.5-.1-.1-.3-.2-.6-.3z"/></svg>
</a>`;

document.getElementById("burger").onclick = () => document.getElementById("menu").classList.toggle("open");

/* Botões "Falar no WhatsApp" dentro do texto: <a data-wa="mensagem"> */
document.querySelectorAll("[data-wa]").forEach(a => {
  a.href = waLink(a.dataset.wa);
  a.target = "_blank";
  a.rel = "noopener";
});
/* Campos que mostram os dados de contato: <span data-info="email|creci|whats"> */
document.querySelectorAll("[data-info]").forEach(el => {
  const k = el.dataset.info;
  if (k === "email") el.innerHTML = `<a href="mailto:${CONFIG.email}">${CONFIG.email}</a>`;
  if (k === "creci") el.textContent = CONFIG.creci;
  if (k === "insta") el.innerHTML = `<a href="${CONFIG.instagram}" target="_blank" rel="noopener">@janainapradocorretoradeimoveis</a>`;
  if (k === "whats") el.innerHTML = `<a href="${waLink("Olá, Jana!")}" target="_blank" rel="noopener">(49) 99154-4122</a>`;
});
