Attempting to perform the InitializeDefaultDrives operation on the 'FileSystem' provider failed.
# BAR DA ELNA — Gestão

Aplicativo web instalável conectado ao Supabase `avzedrxccwvmpxwsptet` (sa-east-1).

## Módulos disponíveis

- **Resumo:** vendas do dia, valor recebido, estoque calculado pelos movimentos, despesas, fiado aberto e atividade recente.
- **Vendas e fiado:** venda com vários itens, baixa de estoque, venda paga/parcial/fiada, histórico, recebimento posterior e cancelamento com devolução dos itens e estorno.
- **Estoque:** saldos derivados de compras, vendas, consumo próprio, perdas, devoluções e ajustes; histórico e auditorias físicas que conciliam a contagem.
- **Produtos:** cadastro, edição, preço de venda, custo unitário, categoria e ativação.
- **Caixa e despesas:** entradas e saídas financeiras, retiradas e recomposição do investimento.
- **Funcionária:** cadastro, jornada diária e pagamentos. A escala exibida é a informada: folga segunda/terça, 15h–19h quarta a sexta, 14h–18h sábado/domingo; salário mensal de R$ 400.
- **Investimento:** rastreio do capital de R$ 1.000, compras relacionadas e recomposição.
- **Relatórios:** posição de estoque, custo estimado, venda potencial, resumo mensal e exportação CSV.

## Publicação

Publique o conteúdo desta pasta em hospedagem HTTPS estática. Configure no Supabase as URLs do site em Authentication → URL Configuration. O login precisa de um usuário criado no Supabase; a chave do navegador é publishable e as tabelas usam RLS.

## Regras e limites conhecidos

- O estoque é reconstruído pelo histórico de movimentos. Faça uma auditoria física inicial antes de usar os saldos para decisões de compra.
- A compra registrada como movimento cria também uma despesa estimada por quantidade × custo unitário. Revise o custo antes de salvar.
- Venda, recebimento de fiado, cancelamento, auditoria, compra de estoque e pagamento da funcionária são gravados em operações atômicas no banco.
- Não há fila de gravação offline, fechamento de turno do caixa, perfis de funcionário/login individual, anexos de recibos nem rotina automática de backup.
- Dados antigos do chat/planilha não devem ser importados por aproximação. Preserve divergências e confirme a data e o saldo físico numa auditoria inicial.
- O endereço público e a publicação final precisam ser conferidos no provedor de hospedagem.

## Segurança

Nunca coloque `service_role`, senha do banco ou outro segredo em `config.js`. Não desative RLS para contornar erros.

