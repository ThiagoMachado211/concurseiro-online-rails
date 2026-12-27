# Homologação comercial v1

Este arquivo é operacional. Não contém documentos pessoais nem credenciais.
Não configure valores fictícios em produção.

## Identificação e revisão

- [ ] Confirmar quem é o fornecedor/controlador (PF ou PJ), dados de identificação
  e endereço de atendimento que podem e devem ser divulgados. Obter revisão
  jurídica do texto e da operação; as páginas são uma minuta técnica inicial.
- [ ] Confirmar atendimento: e-mail monitorado, solicitações de privacidade,
  confirmação de recebimento, identificação proporcional, cancelamento,
  arrependimento e reembolso. Não pedir senhas nem cartões.
- [ ] Revisar retenção de dados e backups, obrigações financeiras, exclusão,
  registros de aceite e procedimentos de atendimento. O aceite é obrigatório
  no formulário, mas não há registro versionado persistente nesta entrega.
- [ ] Confirmar provedores, países, transferências internacionais, mecanismos
  aplicáveis, contratos, critérios de retenção, e direitos de uso das questões.
- [ ] Testar exclusão de conta sem assinatura e procedimento assistido quando há
  registros de cobrança. Cancelar renovação e conferir faturas antes de tratar
  a exclusão. Preservar dados estritamente necessários segundo a legislação.

## Variáveis públicas, configuradas somente após confirmação

- COMMERCIAL_OPERATOR_TYPE: pf ou pj
- COMMERCIAL_OPERATOR_NAME: nome público do fornecedor
- COMMERCIAL_OPERATOR_DOCUMENT: identificação que deve ser publicada
- COMMERCIAL_OPERATOR_ADDRESS: endereço de atendimento que deve ser publicado
- COMMERCIAL_SUPPORT_EMAIL: e-mail público e monitorado
- COMMERCIAL_PRIVACY_EMAIL: opcional; usa o suporte quando ausente
- COMMERCIAL_LEGAL_UPDATED_ON: data da versão, YYYY-MM-DD
- COMMERCIAL_RETENTION_NOTICE: critérios e prazos efetivamente aplicados
- COMMERCIAL_TRANSFER_NOTICE: informações efetivamente verificadas sobre
  transferência, prestadores, países, mecanismos e salvaguardas
- COMMERCIAL_LEGAL_READY: false até revisão; true somente após validação

Todos os valores de identificação e de avisos acima são destinados a
exibição pública; não incluir segredos, chaves ou dados de terceiros.

## Recuperação de acesso

- [ ] Configurar SMTP_HOST, SMTP_USERNAME, SMTP_PASSWORD, SMTP_FROM e
  SMTP_PORT=587 (STARTTLS obrigatório). Utilizar provedor com envio liberado
  pelo ambiente de hospedagem, domínio/remetente verificado, DNS adequado e
  certificado válido. Não salvar a senha no Git.
- [ ] Confirmar que o e-mail de recuperação chega e que o link HTTPS acessa o
  domínio correto; verificar que o token é de uso único.
- [ ] COMMERCIAL_MAIL_VALIDATED=true somente após homologação real do envio.

## Infraestrutura e segurança

- [ ] Confirmar banco de produção, backup restaurável, rollback, TLS verificado
  e configuração de host e proxy. Não desativar TLS.
- [ ] No R2 confirmar bucket privado, sem URL pública/r2.dev/domínio público,
  credenciais de menor privilégio, rotação e regras de CORS necessárias;
  verificar que os objetos não são acessíveis anonimamente.
- [ ] Confirmar rate limits no ambiente efetivo (inclusive múltiplos workers),
  controle de administradores, ferramentas de observabilidade e política de logs.
- [ ] Executar Brakeman e auditoria de dependências com base de avisos atual,
  revisar achados, executar testes e inspeção visual em dispositivo móvel.
- [ ] Homologar Stripe em sandbox isolado: checkout, cobrança, webhook,
  renovação, falha, cancelamento, portal, estorno e expiração. Confirmar
  URLs de termos e privacidade no dashboard e configuração de cancelamento.
- [ ] Não usar credenciais de teste em produção nem credenciais live localmente.
  Não habilitar Stripe real antes da homologação e autorização explícita.
  STRIPE_ENABLED=false pausa novas vendas; preservar webhook e portal dos
  assinantes existentes conforme configuração.

Novos cadastros e checkout em produção exigem identidade revisada,
SMTP configurado e confirmação manual de envio. As contas existentes
continuam podendo autenticar-se. A ausência de avisos de scanner não é
certificação de segurança ou de conformidade.
