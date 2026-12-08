# encoding: utf-8
# =====================================================================
#  ATUALIZADOR DO SITE JANA PRADO IMÓVEIS
#  Lê os imóveis (do Vista, se houver chave; senão, do site público da Gralha;
#  com --local, só de dados/meus-imoveis.json)
#  e monta o site: página de cada imóvel, busca, bairros, página inicial e sitemap.
#
#  Rodar:  cd ~/Documents/"Jana Prado Imóveis"/site && LANG=en_US.UTF-8 /usr/bin/ruby -E UTF-8 atualizar.rb
#  Opções: --campos   lista os campos disponíveis no Vista (para conferir a config)
#          --local    ignora o Vista e usa só dados/meus-imoveis.json
#          --teste ARQ  usa um arquivo JSON no formato de resposta do Vista (para testes)
#  Na hospedagem, a chave vai na variável de ambiente VISTA_CHAVE (e a URL em VISTA_URL).
# =====================================================================
require "json"
require "net/http"
require "uri"
require "fileutils"

Dir.chdir(File.dirname(File.expand_path(__FILE__)))
CFG = JSON.parse(File.read("dados/config-vista.json", encoding: "UTF-8"))
CHAVE = (ENV["VISTA_CHAVE"] || CFG["chave"]).to_s.strip
URL_VISTA = (ENV["VISTA_URL"] || CFG["url"]).to_s.strip.sub(%r{/+$}, "")
DOMINIO = "https://www.janapradoimoveis.com.br"
WHATS = "5549991544122"
HOJE = Time.now.strftime("%Y-%m-%d")
ARGS = ARGV.dup

def log(msg)
  puts "[#{Time.now.strftime('%H:%M:%S')}] #{msg}"
end

# ---------------------------------------------------------------- utilidades
def slug(s)
  s.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-|-$/, "")
end

def brl(v)
  return "Consulte" if v.to_f <= 0
  inteiro = v.to_i.to_s.reverse.scan(/\d{1,3}/).join(".").reverse
  "R$ #{inteiro},00"
end

def num(v)
  s = v.to_s.strip
  return 0 if s.empty?
  s = s.gsub(".", "").sub(",", ".") if s =~ /,\d{1,2}$/
  s.to_f
end

def m2(a)
  format("%.2f", a).sub(".", ",")
end

def h(s)
  s.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;").gsub('"', "&quot;")
end

def wa(txt)
  "https://wa.me/#{WHATS}?text=#{URI.encode_www_form_component(txt).gsub('+', '%20')}"
end

def plural_tipo(t)
  { "Apartamento" => "apartamentos", "Casa" => "casas", "Cobertura" => "coberturas", "Terreno" => "terrenos",
    "Casa em Condomínio" => "casas em condomínio", "Sala" => "salas", "Loja" => "lojas" }[t] || t.to_s.downcase
end

def lista_txt(arr)
  arr.size > 1 ? arr[0..-2].join(", ") + " e " + arr[-1] : arr[0].to_s
end

# ---------------------------------------------------------------- fonte: Vista
def vista_get(caminho, params)
  uri = URI(URL_VISTA + caminho)
  uri.query = URI.encode_www_form(params.merge("key" => CHAVE))
  tentativa = 0
  begin
    tentativa += 1
    req = Net::HTTP::Get.new(uri)
    req["Accept"] = "application/json"
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 20, read_timeout: 90) { |x| x.request(req) }
    raise "HTTP #{res.code}: #{res.body.to_s[0, 300]}" unless res.code == "200"
    j = JSON.parse(res.body)
    if j.is_a?(Hash) && j["status"].to_i >= 400
      raise "Vista respondeu erro #{j['status']}: #{j['message']}"
    end
    j
  rescue StandardError => e
    raise e if tentativa >= 3 || e.message.start_with?("Vista respondeu")
    log "  falhou (#{e.message[0, 120]}), tentando de novo..."
    sleep 3 * tentativa
    retry
  end
end

def respostas_listar
  if (i = ARGS.index("--teste"))
    arq = ARGS[i + 1]
    log "Modo teste: lendo #{arq}"
    return [JSON.parse(File.read(arq, encoding: "UTF-8"))]
  end
  campos = CFG["campos"].values.uniq
  pagina = 1
  paginas = []
  loop do
    pesquisa = { "fields" => campos, "filter" => CFG["filtro"], "paginacao" => { "pagina" => pagina, "quantidade" => CFG["por_pagina"] } }
    j = vista_get("/imoveis/listar", "pesquisa" => JSON.generate(pesquisa), "showtotal" => "1")
    paginas << j
    total_pag = j["paginas"].to_i
    log "  página #{pagina}/#{total_pag} (#{j['total']} imóveis no total)"
    break if pagina >= total_pag || total_pag.zero?
    pagina += 1
    sleep CFG["pausa_segundos"].to_f
  end
  paginas
end

def fotos_vista(ref, atualizado, cache)
  c = cache[ref]
  return c["fotos"] if c && c["atualizado"] == atualizado && !ARGS.include?("--fotos")
  return [] if ARGS.include?("--teste")
  j = vista_get("/imoveis/detalhes", "imovel" => ref, "pesquisa" => JSON.generate("fields" => [{ "Foto" => %w[Foto FotoPequena Destaque Ordem] }]))
  fotos = (j["Foto"] || {}).values.sort_by { |f| [f["Destaque"] == "Sim" ? 0 : 1, f["Ordem"].to_i] }
                       .map { |f| { "g" => f["Foto"], "p" => f["FotoPequena"] || f["Foto"] } }
                       .reject { |f| f["g"].to_s.empty? }
  cache[ref] = { "atualizado" => atualizado, "fotos" => fotos }
  sleep CFG["pausa_segundos"].to_f
  fotos
end

def carregar_vista
  log "Lendo imóveis do Vista..."
  mapa = CFG["campos"]
  meus = JSON.parse(File.read("dados/meus-imoveis.json", encoding: "UTF-8"))
  meus_refs = meus.map { |p| p["ref"] }
  cache_arq = "dados/cache-fotos.json"
  cache = File.exist?(cache_arq) ? JSON.parse(File.read(cache_arq, encoding: "UTF-8")) : {}
  brutos = {}
  respostas_listar.each do |j|
    j.each { |k, v| brutos[v[mapa["ref"]].to_s] = v if v.is_a?(Hash) && v[mapa["ref"]] }
  end
  log "#{brutos.size} imóveis recebidos. Buscando fotos dos novos/alterados..."
  lista = []
  brutos.each_with_index do |(ref, v), i|
    log "  fotos #{i + 1}/#{brutos.size}" if (i + 1) % 200 == 0
    g = ->(k) { v[mapa[k]] }
    p = {
      "ref" => ref, "tipo" => g.("tipo").to_s.strip, "bairro" => g.("bairro").to_s.strip, "cidade" => g.("cidade").to_s.strip,
      "emp" => g.("emp").to_s.strip, "preco" => num(g.("preco")), "dorm" => num(g.("dorm")).to_i, "suites" => num(g.("suites")).to_i,
      "vagas" => num(g.("vagas")).to_i, "area" => num(g.("area")), "area_total" => num(g.("area_total")),
      "banheiros" => num(g.("banheiros")).to_i, "condominio" => num(g.("condominio")), "iptu" => num(g.("iptu")),
      "descricao" => g.("descricao").to_s.strip, "lancamento" => g.("lancamento").to_s == "Sim",
      "atualizado" => g.("atualizado").to_s
    }
    next if p["tipo"].empty? || p["cidade"].empty? || p["bairro"].empty?
    p["meu"] = meus_refs.include?(ref) || (!CFG["meu_codigo_corretor"].to_s.empty? && g.("corretor").to_s == CFG["meu_codigo_corretor"].to_s)
    begin
      p["fotos"] = fotos_vista(ref, p["atualizado"], cache)
    rescue StandardError => e
      log "  sem fotos para #{ref}: #{e.message[0, 100]}"
      p["fotos"] = (cache[ref] || {})["fotos"] || []
    end
    local = "img/imoveis/#{ref}.jpg"
    p["capa"] = File.exist?(local) ? local : (g.("capa").to_s.empty? ? (p["fotos"][0] || {})["g"].to_s : g.("capa").to_s)
    p["capa"] = "img/sem-foto.svg" if p["capa"].to_s.empty?
    lista << p
  end
  vivos = lista.map { |p| p["ref"] }
  cache.select! { |k, _| vivos.include?(k) }
  File.write(cache_arq, JSON.generate(cache)) unless ARGS.include?("--teste")
  lista
end

def carregar_local
  log "Usando só dados/meus-imoveis.json"
  JSON.parse(File.read("dados/meus-imoveis.json", encoding: "UTF-8"))
end

# ---------------------------------------------------------------- fonte: site público da Gralha
# Orientação da TI da Gralha (dez/2026): sem API do Vista; o site lê a pauta do site público da Gralha.
# Lê o sitemap.xml deles e baixa só as páginas de imóvel novas ou alteradas (pela data lastmod),
# devagar, e guarda tudo em dados/cache-gralha.json. Respeita o robots.txt (não acessa /api, /painel).
GRALHA = "https://www.gralhaimoveis.com.br"
GRALHA_UA = "JanaPradoImoveis-atualizador/1.0 (+https://www.janapradoimoveis.com.br)"
GRALHA_PAUSA = (ENV["GRALHA_PAUSA"] || "1.0").to_f      # segundos entre páginas
GRALHA_MAX = (ENV["GRALHA_MAX"] || "2500").to_i        # no máximo N páginas novas por rodada
GRALHA_MINUTOS = (ENV["GRALHA_MINUTOS"] || "150").to_f # e no máximo N minutos baixando

def gralha_get(url)
  uri = URI(url)
  tentativa = 0
  begin
    tentativa += 1
    req = Net::HTTP::Get.new(uri)
    req["User-Agent"] = GRALHA_UA
    req["Accept"] = "text/html,application/xml"
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 20, read_timeout: 60) { |x| x.request(req) }
    return nil if %w[404 410].include?(res.code)
    raise "HTTP #{res.code}" unless res.code == "200"
    res.body.force_encoding("UTF-8")
  rescue StandardError => e
    raise e if tentativa >= 3
    sleep 5 * tentativa
    retry
  end
end

def gralha_maior(v)
  a = v.is_a?(Array) ? v : [v]
  a.map { |x| num(x) }.max.to_f
end

def gralha_ler_imovel(html, ref)
  flight = html.scan(/self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)/m).map { |x| JSON.parse("[#{x[0]}]")[0] }.join
  # o registro completo do imóvel é o maior objeto com este código que tem bairro e finalidade
  inicios = []
  pos = 0
  while (k = flight.index("{\"codigo\":\"#{ref}\"", pos))
    inicios << k
    pos = k + 1
  end
  pos = 0
  while (k = flight.index('"imovel":{', pos))
    inicios << k + 9
    pos = k + 1
  end
  o = nil
  inicios.each do |k|
    cand = gralha_objeto(flight, k)
    next unless cand && cand["codigo"].to_s == ref && cand["bairro"] && cand["finalidade"]
    o = cand if o.nil? || cand.size > o.size
  end
  return nil unless o
  gralha_montar(o, flight)
end

def gralha_objeto(flight, k)
  prof = 0
  fim = nil
  em_txt = false
  esc = false
  i = k
  while i < flight.size
    c = flight[i]
    if em_txt
      if esc then esc = false
      elsif c == "\\" then esc = true
      elsif c == '"' then em_txt = false
      end
    elsif c == '"' then em_txt = true
    elsif c == "{" then prof += 1
    elsif c == "}"
      prof -= 1
      if prof.zero? then fim = i; break end
    end
    i += 1
  end
  return nil unless fim
  JSON.parse(flight[k..fim])
rescue JSON::ParserError
  nil
end

def gralha_montar(o, flight)
  fotos = flight.scan(/"fotos":(\[[^\]]*\])/).map { |x| JSON.parse(x[0]) rescue [] }.max_by(&:size) || []
  fotos = fotos.map { |f| f.to_s.start_with?("http") ? f : GRALHA + f }.uniq
  area = o["area"].is_a?(Hash) ? (o["area"]["ate"] || o["area"]["de"]) : o["area"]
  {
    "ref" => (o["vistaCodigo"] || o["codigo"]).to_s, "tipo" => o["tipo"].to_s.strip, "bairro" => o["bairro"].to_s.strip,
    "cidade" => o["cidade"].to_s.strip, "emp" => o["condominioNome"].to_s.strip, "preco" => num(o["preco"] || o["precoDe"] || o["precoMin"]),
    "dorm" => gralha_maior(o["quartos"]).to_i, "suites" => gralha_maior(o["suites"]).to_i, "vagas" => gralha_maior(o["vagas"]).to_i,
    "area" => num(area), "area_total" => num(o["areaTotal"]), "banheiros" => gralha_maior(o["banheiros"]).to_i,
    "condominio" => num(o["condominio"]), "iptu" => num(o["iptu"]),
    "descricao" => (o["descricao"].is_a?(Array) ? o["descricao"].join("\n") : o["descricao"].to_s).strip,
    "finalidade" => o["finalidade"].to_s, "status" => o["status"].to_s,
    "fotos" => fotos.map { |f| { "g" => f, "p" => f } }
  }
end

def carregar_gralha
  log "Lendo a pauta do site da Gralha (#{GRALHA})..."
  xml = gralha_get("#{GRALHA}/sitemap.xml")
  abort "PARADO: não consegui ler o sitemap da Gralha. O site não foi alterado." if xml.nil?
  mapa = {}
  xml.scan(%r{<url>(.*?)</url>}m).each do |(u)|
    loc = u[%r{<loc>\s*([^<]+?)\s*</loc>}, 1].to_s
    next unless loc.include?("/imovel/")
    mapa[loc] = u[%r{<lastmod>\s*([^<]+?)\s*</lastmod>}, 1].to_s
  end
  abort "PARADO: o sitemap da Gralha veio sem imóveis. O site não foi alterado." if mapa.size < 50
  cache_arq = ENV["GRALHA_CACHE"] || "dados/cache-gralha.json"
  cache = File.exist?(cache_arq) ? JSON.parse(File.read(cache_arq, encoding: "UTF-8")) : {}
  cache.select! { |k, _| mapa.key?(k) }
  pend = mapa.reject { |loc, lm| cache[loc] && cache[loc]["lastmod"] == lm }.keys
  pend = pend.sort_by { |loc| cache[loc] ? 1 : 0 } # novos primeiro
  log "#{mapa.size} imóveis no sitemap; #{pend.size} novos ou alterados para baixar."
  inicio = Time.now
  baixados = 0
  pend.each_with_index do |loc, i|
    if baixados >= GRALHA_MAX || (Time.now - inicio) / 60.0 > GRALHA_MINUTOS
      log "  limite desta rodada atingido; o resto fica para a próxima (#{pend.size - i} pendentes)."
      break
    end
    begin
      html = gralha_get(loc)
      cache[loc] = { "lastmod" => mapa[loc], "p" => html ? gralha_ler_imovel(html, loc[/-(\d+)$/, 1].to_s) : nil }
    rescue StandardError => e
      log "  falhou #{loc}: #{e.message[0, 80]}"
    end
    baixados += 1
    log "  #{baixados}/#{pend.size} baixados" if (baixados % 100).zero?
    File.write(cache_arq, JSON.generate(cache)) if (baixados % 200).zero?
    sleep GRALHA_PAUSA
  end
  File.write(cache_arq, JSON.generate(cache))
  meus = JSON.parse(File.read("dados/meus-imoveis.json", encoding: "UTF-8"))
  meus_por_ref = meus.map { |p| [p["ref"].to_s, p] }.to_h
  lista = []
  vistos = {}
  cache.each do |loc, c|
    p = c["p"]
    next unless p && %w[venda lancamento].include?(p["finalidade"]) && p["status"] != "inativo"
    next if p["ref"].empty? || p["tipo"].empty? || p["cidade"].empty? || p["bairro"].empty? || vistos[p["ref"]]
    p = p.dup
    vistos[p["ref"]] = true
    p["lancamento"] = p["finalidade"] == "lancamento"
    p["meu"] = meus_por_ref.key?(p["ref"])
    p["gralha_url"] = loc
    local = "img/imoveis/#{p['ref']}.jpg"
    p["capa"] = File.exist?(local) ? local : ((p["fotos"][0] || {})["g"] || "img/sem-foto.svg")
    lista << p
  end
  # os imóveis da Jana entram sempre, mesmo que ainda não tenham sido baixados do site da Gralha
  meus.each { |p| lista << p.merge("meu" => true) unless vistos[p["ref"].to_s] }
  lista
end

# ---------------------------------------------------------------- campos do Vista
if ARGS.include?("--campos")
  abort "Preencha url e chave em dados/config-vista.json primeiro." if CHAVE.empty? || URL_VISTA.empty?
  puts JSON.pretty_generate(vista_get("/imoveis/listarcampos", {}))
  exit
end

usar_vista = !ARGS.include?("--local") && ((!CHAVE.empty? && !URL_VISTA.empty?) || ARGS.include?("--teste"))
usar_gralha = !usar_vista && !ARGS.include?("--local")
LISTA = usar_vista ? carregar_vista : (usar_gralha ? carregar_gralha : carregar_local)
usar_vista ||= usar_gralha # daqui para baixo, as duas fontes externas seguem as mesmas regras

# Proteção: se a fonte devolver muito menos imóveis que da última vez, não mexe no site
total_ant = File.exist?("dados/ultimo-total.txt") ? File.read("dados/ultimo-total.txt").to_i : 0
if usar_vista && !ARGS.include?("--teste") && total_ant > 100 && LISTA.size < total_ant * 0.5
  abort "PARADO: a pauta veio com #{LISTA.size} imóveis, mas da última vez eram #{total_ant}. O site não foi alterado."
end
abort "PARADO: nenhum imóvel encontrado. O site não foi alterado." if LISTA.empty?

LISTA.each do |p|
  p["url"] = "imovel/#{slug(p['tipo'])}-#{slug(p['bairro'])}-#{slug(p['cidade'])}-#{p['ref']}.html"
  p["titulo"] = "#{p['tipo']} à venda em #{p['bairro']}, #{p['cidade']}"
  p["bairro_url"] = "bairro-#{slug(p['bairro'])}-#{slug(p['cidade'])}.html"
end
log "#{LISTA.size} imóveis para montar (#{LISTA.count { |p| p['meu'] }} seus)."

# ---------------------------------------------------------------- pedaços de HTML
ICO = {
  bed: '<svg viewBox="0 0 24 24"><path d="M3 18V7M3 13h18v5M21 13a3 3 0 00-3-3H10v3"/><circle cx="6.5" cy="10.5" r="1.5"/></svg>',
  car: '<svg viewBox="0 0 24 24"><path d="M5 16V11l2-5h10l2 5v5M5 16h14M7 16v2M17 16v2"/><circle cx="8" cy="13" r=".8"/><circle cx="16" cy="13" r=".8"/></svg>',
  area: '<svg viewBox="0 0 24 24"><rect x="4" y="4" width="16" height="16"/><path d="M4 9h16M9 4v16"/></svg>'
}

def feats(p)
  f = []
  f << "<span>#{ICO[:bed]}#{p['dorm']} quarto#{p['dorm'] > 1 ? 's' : ''}</span>" if p["dorm"].to_i > 0
  f << "<span>#{ICO[:car]}#{p['vagas']} vaga#{p['vagas'] > 1 ? 's' : ''}</span>" if p["vagas"].to_i > 0
  f << "<span>#{ICO[:area]}#{m2(p['area'])} m²</span>" if p["area"].to_f > 0
  f.join
end

def card(p)
  emp = p["emp"].to_s.empty? ? "" : " · #{h(p['emp'])}"
  <<~C
    <a class="card" href="#{p['url']}">
      <img src="#{h(p['capa'])}" alt="#{h(p['titulo'])}" loading="lazy">
      <span class="tag l">Venda</span><span class="tag r">Cód: #{h(p['ref'])}</span>
      <div class="info"><h3>#{h(p['tipo'])}#{emp}</h3><p class="loc">#{h(p['cidade'])} — #{h(p['bairro'])}</p>
        <div class="feats">#{feats(p)}</div>
        <div class="price"><small>VENDA</small><b>#{brl(p['preco'])}</b></div></div>
    </a>
  C
end

def head(titulo, desc, url, img, extra = "")
  img_abs = img.to_s.start_with?("http") ? img : "#{DOMINIO}/#{img}"
  <<~H
    <!DOCTYPE html>
    <html lang="pt-BR">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    #{extra}<title>#{h(titulo)}</title>
    <meta name="description" content="#{h(desc)}">
    <meta name="robots" content="index, follow">
    <link rel="canonical" href="#{DOMINIO}/#{url}">
    <meta property="og:type" content="website">
    <meta property="og:title" content="#{h(titulo)}">
    <meta property="og:description" content="#{h(desc)}">
    <meta property="og:image" content="#{h(img_abs)}">
    <link rel="icon" href="img/favicon.svg" type="image/svg+xml">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,400;0,500;0,600;0,700;1,400&family=Marcellus&family=EB+Garamond:ital,wght@0,400;0,500;1,400&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="css/paginas.css">
  H
end

FIM = <<~F
  <div id="rod"></div>
  <script src="js/paginas.js"></script>
  </body>
  </html>
F

def escrever(arq, conteudo)
  return if File.exist?(arq) && File.read(arq, encoding: "UTF-8") == conteudo
  File.write(arq, conteudo)
end

def sincroniza(gerados, padrao)
  Dir.glob(padrao).each do |f|
    next if gerados.include?(f)
    File.delete(f)
    log "  removido (saiu da pauta): #{f}"
  end
end

# ---------------------------------------------------------------- página de cada imóvel
POR_BAIRRO = LISTA.group_by { |p| [p["bairro"], p["cidade"]] }
POR_CIDADE = LISTA.group_by { |p| p["cidade"] }
FileUtils.mkdir_p("imovel")

def pagina_imovel(p)
  fotos = [{ "g" => p["capa"], "p" => p["capa"] }] + p["fotos"].reject { |f| f["g"] == p["capa"] }
  fotos = fotos.reject { |f| f["g"].to_s.empty? }
  specs = []
  specs << [p["dorm"], p["dorm"] > 1 ? "quartos" : "quarto"] if p["dorm"] > 0
  specs << [p["suites"], p["suites"] > 1 ? "suítes" : "suíte"] if p["suites"] > 0
  specs << [p["banheiros"], p["banheiros"] > 1 ? "banheiros" : "banheiro"] if p["banheiros"].to_i > 0
  specs << [p["vagas"], p["vagas"] > 1 ? "vagas" : "vaga"] if p["vagas"] > 0
  specs << ["#{m2(p['area'])} m²", "área privativa"] if p["area"] > 0
  specs << ["#{m2(p['area_total'])} m²", "área total"] if p["area_total"].to_f > 0 && p["area_total"] != p["area"]
  specs << [p["tipo"], "tipo do imóvel"] if specs.empty?
  custos = []
  custos << "Condomínio: <b>#{brl(p['condominio'])}</b>" if p["condominio"].to_f > 0
  custos << "IPTU: <b>#{brl(p['iptu'])}</b>" if p["iptu"].to_f > 0
  vizinhos = (POR_BAIRRO[[p["bairro"], p["cidade"]]] - [p]).sort_by { |x| (x["preco"] - p["preco"]).abs }.first(3)
  vizinhos += (POR_CIDADE[p["cidade"]] - [p] - vizinhos).sort_by { |x| (x["preco"] - p["preco"]).abs }.first(3 - vizinhos.size) if vizinhos.size < 3
  desc_txt = p["descricao"].to_s.empty? ? "" : p["descricao"].split(/\n+/).map { |l| "<p>#{h(l.strip)}</p>" }.join
  resumo = [p["dorm"] > 0 ? "#{p['dorm']} quartos" : nil, p["suites"] > 0 ? "#{p['suites']} suíte#{p['suites'] > 1 ? 's' : ''}" : nil,
            p["vagas"] > 0 ? "#{p['vagas']} vaga#{p['vagas'] > 1 ? 's' : ''}" : nil, p["area"] > 0 ? "#{m2(p['area'])} m²" : nil].compact.join(", ")
  desc = "#{p['titulo']}#{resumo.empty? ? '' : ', ' + resumo}. #{brl(p['preco'])}. Cód. #{p['ref']}. Atendimento pelo WhatsApp com a corretora Jana Prado, Gralha Imóveis."
  ld = { "@context" => "https://schema.org", "@type" => "RealEstateListing", "name" => p["titulo"], "url" => "#{DOMINIO}/#{p['url']}",
         "image" => fotos.first(5).map { |f| f["g"].start_with?("http") ? f["g"] : "#{DOMINIO}/#{f['g']}" },
         "offers" => { "@type" => "Offer", "price" => p["preco"].to_i, "priceCurrency" => "BRL", "availability" => "https://schema.org/InStock" },
         "address" => { "@type" => "PostalAddress", "addressLocality" => p["cidade"], "addressRegion" => "SC", "addressCountry" => "BR" } }
  ld.delete("offers") if p["preco"].to_f <= 0
  msg = "Olá, Jana! Tenho interesse no imóvel cód. #{p['ref']} (#{p['tipo']} em #{p['bairro']}, #{brl(p['preco'])}). Podemos agendar uma visita?"
  head("#{p['titulo']} · #{brl(p['preco'])} | Jana Prado Imóveis", desc, p["url"], fotos[0]["g"], "<base href=\"../\">\n") + <<~B
    <script type="application/ld+json">#{JSON.generate(ld)}</script>
    </head>
    <body>
    <div id="cab"></div>
    <main class="wrap imv">
      <p class="crumbs dark"><a href="index.html">Início</a> › <a href="busca.html?cidade=#{URI.encode_www_form_component(p['cidade'])}">#{h(p['cidade'])}</a> › <a href="#{p['bairro_url']}">#{h(p['bairro'])}</a> › Cód. #{h(p['ref'])}</p>
      <div class="imv-grid">
        <div class="galeria" id="galeria" data-fotos="#{h(JSON.generate(fotos))}">
          <div class="g-main"><img id="g-img" src="#{h(fotos[0]['g'])}" alt="#{h(p['titulo'])}"><button class="gnav p" id="g-p" aria-label="Foto anterior">‹</button><button class="gnav n" id="g-n" aria-label="Próxima foto">›</button><span class="gcount" id="g-c">1 / #{fotos.size}</span></div>
          <div class="thumbs" id="g-t">#{fotos.each_with_index.map { |f, k| "<img src=\"#{h(f['p'])}\" data-k=\"#{k}\" loading=\"lazy\" alt=\"Foto #{k + 1}\"#{k.zero? ? ' class="on"' : ''}>" }.join}</div>
        </div>
        <aside class="imv-info">
          <p class="eyebrow">Venda · Cód. #{h(p['ref'])}#{p['lancamento'] ? ' · Lançamento' : ''}</p>
          <h1>#{h(p['titulo'])}</h1>
          <p class="loc">#{h(p['bairro'])}, #{h(p['cidade'])} / SC#{p['emp'].to_s.empty? ? '' : " · #{h(p['emp'])}"}</p>
          <div class="preco"><small>VALOR DE VENDA</small>#{brl(p['preco'])}</div>
          #{custos.empty? ? '' : "<p class=\"custos\">#{custos.join(' · ')}</p>"}
          <div class="specs">#{specs.map { |b, t| "<div><b>#{h(b)}</b><span>#{h(t)}</span></div>" }.join}</div>
          <div class="cta">
            <a class="btn w" href="#{h(wa(msg))}" target="_blank" rel="noopener">Agendar visita</a>
            <a class="btn o2" href="#{h(wa("Olá, Jana! Quero mais informações sobre o imóvel cód. #{p['ref']}."))}" target="_blank" rel="noopener">Mais informações</a>
            <button class="btn o2" id="share" data-url="#{DOMINIO}/#{p['url']}" data-t="#{h(p['titulo'])}">Compartilhar</button>
          </div>
          <p class="aviso">O endereço exato é informado no agendamento da visita. Valores sujeitos a alteração.</p>
        </aside>
      </div>
      #{desc_txt.empty? ? '' : "<section class=\"imv-desc\"><h2>Sobre o imóvel</h2>#{desc_txt}</section>"}
      <section class="imv-desc">
        <h2>Morar em #{h(p['bairro'])}</h2>
        <p>#{h((TEXTOS["#{p['bairro']}|#{p['cidade']}"] || ["Conheça os imóveis à venda em #{p['bairro']}, #{p['cidade']}."])[0])} <a href="#{p['bairro_url']}">Ver todos os imóveis em #{h(p['bairro'])} →</a></p>
      </section>
      #{vizinhos.empty? ? '' : "<h2 class=\"lista-tit\">Você também pode gostar</h2><div class=\"grid-cards\">#{vizinhos.map { |x| card(x) }.join}</div>"}
      <div style="height:70px"></div>
    </main>
    <script src="js/imovel.js"></script>
  B
end

TEXTOS = JSON.parse(File.read("dados/textos-bairros.json", encoding: "UTF-8"))
gerados = []
LISTA.each do |p|
  escrever(p["url"], pagina_imovel(p) + FIM)
  gerados << p["url"]
end
sincroniza(gerados, "imovel/*.html")
log "#{gerados.size} páginas de imóvel prontas."

# ---------------------------------------------------------------- páginas de bairro
LIMITE_BAIRRO = 60
paginas_b = POR_BAIRRO.sort_by { |(b, c), ps| [-ps.size, c == "Florianópolis" ? 0 : 1, b] }
gerados_b = []
paginas_b.each do |(bairro, cidade), ps|
  ps = ps.sort_by { |p| [p["meu"] ? 0 : 1, -p["preco"]] }
  arq = ps.first["bairro_url"]
  tipos = lista_txt(ps.map { |p| plural_tipo(p["tipo"]) }.uniq.first(4))
  min, max = ps.map { |p| p["preco"] }.reject(&:zero?).minmax
  faixa = min.nil? ? "" : (min == max ? brl(min) : "de #{brl(min)} a #{brl(max)}")
  texto = TEXTOS["#{bairro}|#{cidade}"] || ["#{bairro} é um dos bairros de #{cidade} com imóveis à venda na pauta da Gralha Imóveis.", "Fale comigo para conhecer as opções e agendar visitas."]
  qtd = ps.size > 1 ? "#{ps.size} imóveis" : "1 imóvel"
  busca = "busca.html?cidade=#{URI.encode_www_form_component(cidade)}&bairro=#{URI.encode_www_form_component(bairro)}"
  outros = paginas_b.reject { |(b, c), _| b == bairro && c == cidade }.select { |(_, c), _| c == cidade }.first(10)
  ld = { "@context" => "https://schema.org", "@type" => "ItemList", "name" => "Imóveis à venda em #{bairro}, #{cidade}",
         "numberOfItems" => ps.size, "itemListElement" => ps.first(LIMITE_BAIRRO).each_with_index.map { |p, i| { "@type" => "ListItem", "position" => i + 1, "url" => "#{DOMINIO}/#{p['url']}" } } }
  corpo = <<~B
    <script type="application/ld+json">#{JSON.generate(ld)}</script>
    </head>
    <body>
    <div id="cab"></div>
    <section class="page-hero bairro-hero" style="background-image:linear-gradient(90deg,rgba(11,34,51,.94),rgba(11,34,51,.72)),url('#{h(ps.first['capa'])}')">
      <div class="wrap">
        <p class="crumbs"><a href="index.html">Início</a> › <a href="bairros.html">Bairros</a> › #{h(bairro)}</p>
        <p class="eyebrow">#{h(cidade)} · SC</p>
        <h1>Imóveis à venda em #{h(bairro)}</h1>
        <p>#{qtd} · #{h(tipos)}#{faixa.empty? ? '' : " · #{faixa}"}</p>
      </div>
    </section>
    <main class="wrap">
      <section class="bairro-sobre">
        <div>
          <h2>Morar em #{h(bairro)}</h2>
          <p>#{h(texto[0])}</p>
          <p>#{h(texto[1])}</p>
        </div>
        <div class="bairro-cta">
          <h3>Procura algo específico em #{h(bairro)}?</h3>
          <p>Me diga o que você procura e eu separo as melhores opções da pauta da Gralha Imóveis para você.</p>
          <a class="btn w" data-wa="Olá, Jana! Procuro imóvel em #{h(bairro)}, #{h(cidade)}. Pode me ajudar?">Falar no WhatsApp</a>
        </div>
      </section>
      <h2 class="lista-tit">#{ps.size > 1 ? 'Imóveis disponíveis' : 'Imóvel disponível'} em #{h(bairro)}</h2>
      <div class="grid-cards">
    #{ps.first(LIMITE_BAIRRO).map { |p| card(p) }.join}
      </div>
      #{ps.size > LIMITE_BAIRRO ? "<p style=\"text-align:center;margin-top:30px\"><a class=\"btn g\" href=\"#{h(busca)}\">Ver todos os #{ps.size} imóveis em #{h(bairro)} →</a></p>" : ''}
      <nav class="outros">
        <h3>Outros bairros em #{h(cidade)}</h3>
        <div>#{outros.map { |(b, _), l| "<a href=\"#{l.first['bairro_url']}\">#{h(b)} <small>#{l.size}</small></a>" }.join}<a href="bairros.html"><b>Ver todos →</b></a></div>
      </nav>
    </main>
  B
  escrever(arq, head("Imóveis à venda em #{bairro}, #{cidade} | Jana Prado Imóveis",
                     "#{qtd} à venda em #{bairro}, #{cidade}/SC: #{tipos}#{faixa.empty? ? '' : ', ' + faixa}. Atendimento pelo WhatsApp com a corretora Jana Prado, Gralha Imóveis.",
                     arq, ps.first["capa"]) + corpo + FIM)
  gerados_b << arq
end
sincroniza(gerados_b, "bairro-*.html")

cidades_ord = POR_CIDADE.keys.sort_by { |c| [c == "Florianópolis" ? 0 : 1, -POR_CIDADE[c].size, c] }
blocos = cidades_ord.map do |c|
  bs = paginas_b.select { |(_, cc), _| cc == c }
  "<h2 class=\"lista-tit\">#{h(c)} <small class=\"qtd\">#{POR_CIDADE[c].size} imóveis</small></h2><div class=\"bairros-grid\">" +
    bs.map { |(b, _), l| "<a class=\"bairro-card\" href=\"#{l.first['bairro_url']}\"><img src=\"#{h(l.first['capa'])}\" alt=\"Imóveis em #{h(b)}\" loading=\"lazy\"><span><b>#{h(b)}</b><small>#{l.size > 1 ? "#{l.size} imóveis" : '1 imóvel'}</small></span></a>" }.join + "</div>"
end
escrever("bairros.html", head("Imóveis à venda por bairro em Florianópolis e região | Jana Prado Imóveis",
  "Imóveis à venda por bairro em #{lista_txt(cidades_ord.first(5))}, com a corretora Jana Prado, Gralha Imóveis.", "bairros.html", LISTA.first["capa"]) + <<~B + FIM)
  </head>
  <body>
  <div id="cab"></div>
  <section class="page-hero">
    <div class="wrap">
      <p class="crumbs"><a href="index.html">Início</a> › Bairros</p>
      <p class="eyebrow">Onde você quer morar?</p>
      <h1>Imóveis à venda por bairro</h1>
      <p>Escolha o bairro e veja os imóveis disponíveis. Não sabe qual escolher? Leia o <a href="blog-melhores-bairros-para-morar-em-florianopolis.html" style="color:var(--gold)">guia de bairros</a>.</p>
    </div>
  </section>
  <main class="wrap">
  #{blocos.join("\n")}
  <div style="height:80px"></div>
  </main>
B
log "#{gerados_b.size} páginas de bairro prontas."

# ---------------------------------------------------------------- dados da busca
busca = LISTA.map do |p|
  { "r" => p["ref"], "t" => p["tipo"], "b" => p["bairro"], "c" => p["cidade"], "p" => p["preco"].to_i, "q" => p["dorm"], "s" => p["suites"],
    "v" => p["vagas"], "a" => p["area"], "e" => p["emp"], "f" => p["capa"], "u" => p["url"], "m" => p["meu"] ? 1 : 0, "l" => p["lancamento"] ? 1 : 0 }
end
FileUtils.mkdir_p("dados")
escrever("dados/busca.json", JSON.generate(busca))

# ---------------------------------------------------------------- página inicial (imoveis.js)
n = CFG["destaques_na_inicial"].to_i
meus = LISTA.select { |p| p["meu"] }.sort_by { |p| -p["preco"] }
outros = (LISTA - meus).select { |p| p["preco"] > 0 && !p["capa"].to_s.empty? }.sort_by { |p| -p["preco"] }
inicial = (meus + outros).first([n, meus.size].max)
campos_ini = %w[ref bairro cidade tipo emp preco dorm suites vagas area capa url meu]
resumo = { "total" => LISTA.size, "cidades" => POR_CIDADE.keys.sort_by { |c| -POR_CIDADE[c].size },
           "tipos" => LISTA.map { |p| p["tipo"] }.uniq.sort_by { |t| -LISTA.count { |p| p["tipo"] == t } },
           "bairros" => POR_BAIRRO.size, "atualizado" => Time.now.strftime("%d/%m/%Y %H:%M"),
           "populares" => POR_BAIRRO.sort_by { |_, ps| -ps.size }.first(18).map { |(b, c), ps| { "b" => b, "c" => c, "t" => ps.group_by { |p| p["tipo"] }.max_by { |_, v| v.size }[0] } } }
escrever("imoveis.js", "// GERADO AUTOMATICAMENTE por atualizar.rb em #{resumo['atualizado']}. Não edite à mão.\n" \
  "window.IMOVEIS = #{JSON.generate(inicial.map { |p| p.select { |k, _| campos_ini.include?(k) } })};\n" \
  "window.PAUTA = #{JSON.generate(resumo)};\n")

# ---------------------------------------------------------------- sitemap
fixas = %w[busca.html bairros.html blog.html blog-como-comprar-imovel-em-florianopolis.html blog-melhores-bairros-para-morar-em-florianopolis.html
           blog-financiamento-imobiliario-e-fgts.html blog-comprar-imovel-na-planta-em-florianopolis.html
           blog-custos-para-comprar-imovel-itbi-escritura-registro.html politica-de-privacidade.html termos-de-uso.html]
urls = ["  <url><loc>#{DOMINIO}/</loc><lastmod>#{HOJE}</lastmod><changefreq>daily</changefreq><priority>1.0</priority></url>"]
fixas.each { |a| urls << "  <url><loc>#{DOMINIO}/#{a}</loc><priority>#{a.start_with?('blog', 'politica', 'termos') ? '0.4' : '0.8'}</priority></url>" }
gerados_b.each { |a| urls << "  <url><loc>#{DOMINIO}/#{a}</loc><lastmod>#{HOJE}</lastmod><changefreq>daily</changefreq><priority>0.7</priority></url>" }
gerados.each { |a| urls << "  <url><loc>#{DOMINIO}/#{a}</loc><priority>0.6</priority></url>" }
escrever("sitemap.xml", "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n#{urls.join("\n")}\n</urlset>\n")

File.write("dados/ultimo-total.txt", LISTA.size.to_s) if usar_vista && !ARGS.include?("--teste")
log "Pronto! #{LISTA.size} imóveis · #{gerados_b.size} bairros · #{POR_CIDADE.size} cidades · sitemap com #{urls.size} páginas."
