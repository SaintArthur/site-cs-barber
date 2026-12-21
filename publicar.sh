#!/usr/bin/env bash
# Publica o site: limpa os comentários e envia para o S3, invalidando o cache do CloudFront.
#
# A limpeza não é economia de bytes — é o que impede que anotação de trabalho chegue ao navegador
# de quem visita. As notas deste site falavam de pendências, fases de lançamento, nome de parceiro
# e tamanho da base de clientes. Nada disso aparecia na tela, mas qualquer pessoa lia em "exibir
# código-fonte", e o repositório é público.
#
# Os comentários continuam no repositório: quem dá manutenção precisa deles. Só o arquivo
# publicado sai limpo, e sai limpo SEMPRE — inclusive das anotações que ainda nem foram escritas.
set -euo pipefail

node ferramentas/testar-limpeza.js
BUCKET=csbarber-site-359334423263
DIST=E2LWH60TN44H42
REGIAO=sa-east-1

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
node ferramentas/limpar-comentarios.js index.html "$TMP/index.html"

# O cache-control NAO e opcional aqui. Sem ele o objeto sobe sem cabecalho de
# cache nenhum, e o navegador inventa um: a regra heuristica guarda a pagina
# por cerca de 10% do tempo decorrido desde o Last-Modified. Como o arquivo
# anterior costuma ser de semanas atras, isso da DIAS de cache -- e um celular
# que abriu o site antes da publicacao continua mostrando a versao velha, sem
# revalidar, muito depois de a nova estar no ar. Foi o que aconteceu com o
# aviso de "em breve" do CS Bella: no ar desde 22/10, invisivel no celular.
# max-age=0 + must-revalidate: o navegador pode guardar, mas tem de perguntar
# antes de usar; quando nada mudou a resposta e um 304 barato.
aws s3 cp "$TMP/index.html" "s3://$BUCKET/index.html" --region "$REGIAO" \
  --content-type "text/html; charset=utf-8" \
  --cache-control "public, max-age=0, must-revalidate"
aws s3 cp robots.txt "s3://$BUCKET/robots.txt" --region "$REGIAO" \
  --content-type "text/plain; charset=utf-8"
aws s3 cp sitemap.xml "s3://$BUCKET/sitemap.xml" --region "$REGIAO" \
  --content-type "application/xml; charset=utf-8"
# /favicon.ico na raiz: é onde o Google e navegadores antigos procuram o ícone primeiro.
aws s3 cp favicon.ico "s3://$BUCKET/favicon.ico" --region "$REGIAO" \
  --content-type "image/x-icon" --cache-control "public, max-age=86400"
aws s3 sync assets "s3://$BUCKET/assets" --region "$REGIAO" --exclude "_originais/*" --delete
aws cloudfront create-invalidation --distribution-id "$DIST" --paths "/*" \
  --query 'Invalidation.{Id:Id,Status:Status}' --output text
echo "publicado."
