# BAR DA ELNA — PWA (primeira versão)

Interface inicial instalável com autenticação Supabase e cadastro de produtos. Banco dedicado: `avzedrxccwvmpxwsptet` (sa-east-1).

## Publicação
1. Publique os arquivos desta pasta em um host HTTPS estático (ex.: Cloudflare Pages).
2. A raiz publicada deve conter `index.html`, `config.js`, `app.js`, `styles.css`, `manifest.webmanifest`, `sw.js` e `icon.svg`.
3. No Supabase, configure Authentication > URL Configuration com a URL final do site e URLs de redirecionamento.
4. Crie o primeiro usuário pela tela. Se confirmação de e-mail estiver ativa, confirme o endereço.

## Segurança
- `config.js` contém somente a chave publishable do Supabase, própria para frontend. Nunca colocar `service_role`, senha de banco ou segredo neste arquivo.
- RLS está habilitado nas tabelas públicas e as políticas limitam os registros ao usuário autenticado.
- Não desabilitar RLS para “fazer funcionar”.

## Limitações desta etapa
- Ainda não há publicação/URL pública nem repositório GitHub criado.
- O cache offline cobre somente o shell estático. Não há fila de gravação offline nem sincronização automática de movimentos.
- Estoque atual permanece como “—” até a implementação do cálculo por movimentos e auditorias confirmadas.
- Nenhum histórico, saldo ou produto do bar foi importado; cadastro inicial deve ser conferido antes de operação real.
- A tela de vendas, fiado, caixa, despesas, auditorias, funcionários, relatórios e backups ainda será implementada.
