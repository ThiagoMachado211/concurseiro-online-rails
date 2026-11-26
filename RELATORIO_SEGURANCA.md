# Auditoria de segurança do Concurseiro Online

26 de novembro de 2026

## Achados e correções

| Prioridade | Área | Achado e tratamento |
| --- | --- | --- |
| Alta | HTTPS, domínio e URLs | A aplicação não forçava HTTPS, não restringia o cabeçalho `Host` em produção e usava `example.com` nos e-mails. Ativei redirecionamento HTTPS e HSTS, restringi o host a `APP_HOST` e usei esse domínio com HTTPS nos links gerados pelo mailer. O padrão local permite somente `localhost`. |
| Alta | Contas desativadas | O campo `active` não participava da autenticação. O Devise agora rejeita o login de contas desativadas e bloqueia o uso de uma sessão já aberta na próxima requisição autenticada. |
| Alta | Abuso dos formulários de autenticação | Login, cadastro e solicitações de recuperação não tinham limites na aplicação. Acrescentei limites por IP de 15 em 5 minutos para login, 10 em 15 minutos para cadastro e 5 em 15 minutos para recuperação. A recuperação usa resposta genérica para reduzir a exposição de quais e-mails têm conta. O mínimo de 12 caracteres vale para novas senhas. |
| Média | Cookies e cache | Explicitei `HttpOnly`, `SameSite=Lax` e `Secure` em produção para os cookies de sessão e de “Lembrar-me”. As páginas da aplicação e do Devise agora enviam `Cache-Control: no-store`. |
| Média | XSS, enquadramento e vazamento via URL | A CSP estava comentada. A política restringe scripts à origem e a scripts com nonce, bloqueia objetos e enquadramento, e restringe o destino dos formulários à origem. Os estilos inline existentes foram mantidos para preservar o gráfico e os indicadores. Em produção, `Referrer-Policy: no-referrer` reduz a propagação de URLs que contenham tokens. |
| Baixa | Rotas de armazenamento | Desativei as rotas padrão do Active Storage. O projeto não declara anexos Active Storage, e a importação de PDF recebe o arquivo em uma rota administrativa própria. |
| Alta antes da publicação | Termos de Uso, privacidade e cookies | Não encontrei páginas públicas de Termos de Uso ou Política de Privacidade, nem registro de aceite. A publicação depende dos dados do responsável pelo serviço e das regras comerciais e operacionais reais. |

## Controles existentes verificados

- **SQL injection.** A busca de questões usa um parâmetro vinculado com escape dos curingas de `LIKE`. Os filtros usam hashes do Active Record e as expressões SQL de agregação são constantes. A revisão manual e o Brakeman não apontaram injeção nas consultas revisadas.
- **Autorização e isolamento.** Os controladores administrativos herdam a verificação de perfil. O histórico e o desempenho usam tentativas da conta autenticada, o desempenho verifica o acesso ao plano no servidor e o envio de resposta procura apenas questões publicadas. O cadastro não permite atribuir privilégios administrativos ou de plano.
- **CSRF e redirecionamentos.** O Rails protege formulários e operações de escrita, o logout usa DELETE e o retorno após uma resposta inválida proíbe outro host.
- **Importação de PDF.** A rota exige administrador. O importador limita o arquivo a 8 MB, verifica a assinatura PDF, passa argumentos separados ao `pdftotext` e aplica timeout de 20 segundos. O limite de texto é conferido após a extração. Em produção ainda é necessário confirmar o limite de corpo no proxy, os limites de recursos do processo e a versão corrigida do Poppler.
- **Segredos e logs.** Os parâmetros sensíveis mais comuns são filtrados, a senha do administrador inicial vem do ambiente e as chaves Rails são excluídas do Git e da imagem Docker. A verificação por nomes de arquivos não encontrou chaves privadas ou arquivos `.env` no histórico acessível. Não houve inspeção dos segredos ou logs do ambiente de produção.

## Cookies, Termos de Uso e Privacidade

O código revisado utiliza cookie primário de sessão para autenticação e proteção de formulários e o cookie opcional de “Lembrar-me” do Devise, com duração padrão de duas semanas. Não identifiquei código de publicidade ou analytics no repositório. O inventário precisa ser confirmado no site publicado, incluindo eventuais scripts injetados pelo provedor de hospedagem.

Os **Termos de Uso** precisam identificar o responsável pelo serviço e cobrir a conta, as regras de acesso aos planos, a origem e as permissões de uso das questões, os canais de atendimento e as condições de cobrança, cancelamento e reembolso que se aplicarem. Se o produto exigir aceite contratual, é preciso publicar uma versão identificável e guardar a versão e a data do aceite.

O **Aviso de Privacidade** precisa documentar nome, e-mail, dados de autenticação, histórico de respostas, desempenho e dados técnicos observados na operação. Ainda faltam confirmação das finalidades, bases legais, prazos de retenção, prestadores, procedimentos de exclusão e canal para direitos dos titulares. A documentação de cookies deve informar finalidade e duração e refletir o inventário do site publicado. [Guia sobre cookies da ANPD](https://www.gov.br/anpd/pt-br/centrais-de-conteudo/materiais-educativos-e-publicacoes/guia_orientativo_cookies_e_protecao_de_dados_pessoais)

## Testes executados

| Verificação | Resultado |
| --- | --- |
| Suíte Rails com PostgreSQL em banco isolado, incluindo regressões de segurança | 22 testes e 145 asserções. Nenhuma falha, erro ou teste ignorado. |
| Simulação local com configuração de produção | Redirecionamento HTTPS 301, rejeição de domínio não permitido com 403, HSTS, CSP, Referrer-Policy, flags do cookie de sessão e rejeição de POST sem token CSRF com 422. O login devolveu 429 na 16ª tentativa dentro da janela. |
| Brakeman | Nenhum aviso de segurança. |
| Bundler Audit com a base pública atualizada | Nenhuma vulnerabilidade conhecida nas gems do lockfile. |
| RuboCop nos arquivos revisados | Apontou ocorrências preexistentes de formatação no controlador base e nas configurações de Devise e rotas. |

## Validação no ambiente publicado

Os testes locais usaram Ruby 3.3.8 no WSL. O projeto declara Ruby 3.4.13 para CI e imagem Docker. A revisão não incluiu tráfego do domínio público, configuração efetiva do proxy, certificados, entrega de e-mail, navegador, backups ou recuperação de incidentes. O audit de importmap não se aplica ao estado atual do repositório, que não inclui `config/importmap.rb`. Os fluxos de interface que dependem de JavaScript, como confirmações de exclusão, precisam ser validados no navegador.

Antes do deploy, configure `APP_HOST` e confirme HTTPS, o cabeçalho de IP real, a configuração de cache compartilhado ou limites no proxy, o envio de recuperação de senha e a proteção de credenciais de produção. Para contas administrativas, ainda faltam MFA e trilha de auditoria das alterações. [Guia de Segurança do Rails](https://guides.rubyonrails.org/security.html)
