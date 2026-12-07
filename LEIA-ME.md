# Site Jana Prado Imóveis

Para ver o site no computador, rode o servidor local e abra http://127.0.0.1:8765/index.html. Funciona melhor com internet, por causa das fontes e das fotos do Vista.

## Antes de colocar no ar, confira
No fim do `index.html`, no bloco **CONFIGURAÇÃO**, e também em `js/paginas.js`:
- `whatsapp`: (49) 99154-4122
- `email`: janaina.prado@gralhavendas.com.br
- `creci`: CRECI-SC 77213-F

## Para deixar ainda melhor
- **Sua foto profissional**: hoje o painel "Quem é Jana Prado" mostra a logo. Coloque sua foto em `img/` e me peça para trocar.
- **Depoimentos**: mande 3 mensagens reais de clientes e eu incluo. Não inventei depoimentos.
- **Instagram e redes sociais**: me passe os links e eu coloco no topo e no rodapé.

## Imóveis: tudo sai do atualizador
- **Tudo que vem dos imóveis é gerado pelo `atualizar.rb`. Não edite à mão:** `imoveis.js`, `imovel/*.html`, `bairro-*.html`, `bairros.html`, `dados/busca.json`, `sitemap.xml`.
- Para rodar no computador:
  `cd ~/Documents/"Jana Prado Imóveis"/site && LANG=en_US.UTF-8 /usr/bin/ruby -E UTF-8 atualizar.rb`
- Sem chave do Vista, ele usa `dados/meus-imoveis.json` (os 21 imóveis da Jana, com 587 fotos).
- Com a chave (variável `VISTA_CHAVE`, ou `dados/config-vista.json` só no computador), ele lê a pauta inteira do Vista.
- Opções:
  - `--campos`: mostra os campos do Vista;
  - `--local`: força os 21 imóveis;
  - `--teste arquivo.json`: testa com dados de exemplo.
- O site mostra só bairro e cidade, **nunca o endereço completo**.
- Capas próprias: uma foto em `img/imoveis/{código}.jpg` tem preferência sobre a capa do Vista.
- Imóvel sem foto aparece com `img/sem-foto.svg` ("Fotos em breve").
- Texto de cada bairro: `dados/textos-bairros.json`. Bairro sem texto ganha um texto padrão.

## O que o atualizador monta
- **`imovel/…-{código}.html`**: uma página por imóvel, com galeria, preço, condomínio e IPTU, descrição, botão de WhatsApp com o código e imóveis parecidos.
- **`busca.html`**: busca com filtros (cidade, bairro, tipo, código, preço, quartos, ordem), 24 por vez com "carregar mais". O link pode ser compartilhado, por exemplo `busca.html?cidade=Florianópolis&quartos=3`.
- **`bairros.html` + `bairro-*.html`**: uma página por bairro, com até 60 imóveis e um link para a busca completa.
- **Página inicial**: os seus imóveis primeiro, depois os destaques da pauta (até 40), e o total da pauta.
- **`sitemap.xml`**: todas as páginas, para o Google.

## Páginas fixas
- `blog.html` + 3 artigos (`blog-*.html`), `politica-de-privacidade.html`, `termos-de-uso.html`.
- Visual em `css/paginas.css`. Cabeçalho, rodapé e WhatsApp em `js/paginas.js`.
- Novo artigo: copie um `blog-*.html`, troque título, texto e foto e adicione um card em `blog.html`. Depois acrescente o arquivo na lista `fixas` do `atualizar.rb`, para ele entrar no sitemap.
- Política e Termos são modelos: peça ao jurídico ou ao marketing da Gralha para conferir antes de publicar.

## Logo
`img/logo.svg` (completa) e `img/favicon.svg` (ícone).

## Colocar no ar
Veja `../COMO-COLOCAR-O-SITE-NO-AR.md`. O site fica no GitHub Pages (grátis) com o domínio do Registro.br. O arquivo `.github/workflows/atualizar.yml` roda o atualizador todo dia às 3h e publica.
