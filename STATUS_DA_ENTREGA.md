Attempting to perform the InitializeDefaultDrives operation on the 'FileSystem' provider failed.
# BAR DA ELNA — Estado da entrega

## Implementado

- Painel com resumo de vendas, recebido, estoque, despesas, fiado e atividade recente.
- Cadastro, edição e ativação de produtos, com categoria, unidade, custo e preço.
- Vendas com vários itens, pagamento total/parcial/fiado, baixa de estoque e histórico.
- Recebimento de fiado e cancelamento de venda com devolução ao estoque e estorno financeiro.
- Compras, consumo próprio, perdas, devoluções e ajustes manuais de estoque.
- Auditoria física que compara saldo esperado com contagem e registra as diferenças.
- Lançamentos de entradas, despesas, retiradas e pagamentos da funcionária.
- Registro diário de presença/horários e pagamentos da funcionária.
- Rastreio do investimento de R$ 1.000.
- Relatórios de posição de estoque, custo estimado, venda potencial, resumo financeiro mensal e exportação CSV.
- Operações de venda, recebimento de fiado, cancelamento, auditoria, compra e pagamento da funcionária executadas em transações no Supabase.

## Banco conectado

Projeto Supabase `bar-da-elna` (`avzedrxccwvmpxwsptet`). A estrutura já tinha 26 produtos, 17 movimentos de estoque, 1 auditoria com 23 itens, 4 lançamentos financeiros e 1 lançamento de investimento. As novas migrações adicionam as operações transacionais; não substituem nem apagam os dados existentes.

## Ainda necessário antes de considerar em operação

1. Confirmar no Cloudflare que a nova versão da branch `main` terminou o deploy e está servindo o endereço HTTPS no celular. Os arquivos já foram enviados ao GitHub; não consegui confirmar o estado atual do Worker a partir deste ambiente.
2. Entrar com o usuário real e conferir uma auditoria física inicial. As quantidades e movimentos existentes devem ser reconciliados com o estoque no bar antes de confiar nos saldos.
3. Importar ou reconciliar, com as datas e valores conferidos, o histórico completo da planilha/conversas. O banco contém dados-base, mas não há garantia de que todas as compras, vendas, fiados e despesas antigas estejam importadas.
4. Validar uma venda, um fiado, um pagamento, uma compra, uma auditoria e um pagamento da funcionária no site publicado, usando o login real.
5. Decidir se o controle precisa de abertura e fechamento de caixa por turno, com contagem de dinheiro, Pix e cartão. O módulo atual registra entradas e saídas financeiras, mas não tem sessão de caixa/fechamento de turno.
6. Configurar e validar rotina de backup. O aplicativo não cria backup automático.

## Limites atuais

- Não guarda novos lançamentos offline nem sincroniza alterações feitas sem internet.
- Escala semanal da funcionária está exibida conforme os dados informados, mas não existe cadastro editável de escala recorrente.
- Não há perfis separados para funcionário e administrador; o acesso atual depende das políticas RLS e do usuário autenticado.
- Relatórios mostram os registros presentes no banco. Dados antigos não confirmados não foram inventados para preencher lacunas.

