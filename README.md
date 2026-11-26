# README

## Administrador inicial

Para criar a primeira conta administrativa, configure `SEED_ADMIN_EMAIL` e
`SEED_ADMIN_PASSWORD` no ambiente e execute `ruby bin/rails db:seed`. Use uma senha
exclusiva e armazene-a fora do repositório. Com as duas variáveis ausentes, o seed
carrega os dados de exemplo. Reexecutar o seed com o mesmo e-mail preserva a
senha e as permissões da conta existente.

## Importação de questões

Depois de aplicar as migrações com `ruby bin/rails db:migrate`, execute
`ruby bin/rails questions:import_prf` para importar o JSON da PRF.
Os registros entram em revisão. Cada reinício da numeração no arquivo
define um lote separado. Os lotes representam a ordem do JSON e não
identificam cadernos oficiais. Reexecutar a tarefa preserva os itens já
cadastrados no mesmo lote. Confira a origem e o gabarito antes de publicar.

Em **Administração → Questões → Importar PDF**, selecione a prova e
a disciplina inicial. O servidor precisa do utilitário `pdftotext`
(Poppler), incluído na imagem Docker. O importador usa a camada de texto do
PDF e reconhece marcadores como “QUESTÃO 1” ou “ITEM 1” em linha própria.
Revise os enunciados, a classificação e o gabarito antes de publicar.

## Planos e acesso ao Desempenho

O plano grátis permite 10 respostas por dia e exibe apenas o histórico do dia
atual. A contagem reinicia à meia-noite no horário de Brasília. O plano pago
permite responder sem cota diária e filtra o histórico por 24 horas, 7, 15, 30
ou 90 dias, além do total.

O painel **Desempenho** é liberado por conta. Para ativá-lo, defina
`USER_EMAIL` com o e-mail da conta e `PAID_ACCESS=true` no ambiente, depois
execute `ruby bin/rails users:paid_access`. Use `PAID_ACCESS=false` com
a mesma tarefa para revogar o acesso. A ativação é manual.

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...

## Segurança em produção

Defina `APP_HOST` com o domínio público, sem protocolo, porta ou caminho.
O Rails aceita esse domínio e usa HTTPS para os links de recuperação de
senha. Sem essa configuração, o único host permitido é `localhost`.

Se o proxy encerrar o TLS, preserve o host público e encaminhe
`X-Forwarded-Proto: https`. Use `APP_ASSUME_SSL=true` somente se o proxy
redirecionar HTTP para HTTPS e o processo Rails estiver inacessível
diretamente pela internet. A configuração de proxy também deve preservar
o IP real do cliente para que o limite de requisições funcione corretamente.

O login, a recuperação de senha e o cadastro têm limites por IP. Em um
deploy com várias instâncias, use um cache compartilhado que suporte
incremento atômico ou aplique limites equivalentes no proxy de entrada.

Veja [o relatório da auditoria](RELATORIO_SEGURANCA.md).
