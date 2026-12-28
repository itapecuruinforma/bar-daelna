(() => {
  const $ = (id) => document.getElementById(id);
  const cfg = window.BAR_CONFIG || {};
  const ready = window.supabase && cfg.SUPABASE_URL && cfg.SUPABASE_ANON_KEY;
  const client = ready ? window.supabase.createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY) : null;
  const authView = $('authView'), appView = $('appView'), authMessage = $('authMessage');
  $('today').textContent = new Intl.DateTimeFormat('pt-BR', {dateStyle:'full'}).format(new Date());

  const setMessage = (message) => { authMessage.textContent = message; };
  function showApp(on) {
    authView.classList.toggle('hidden', on);
    appView.classList.toggle('hidden', !on);
    $('logoutBtn').classList.toggle('hidden', !on);
  }
  function money(value) {
    return value == null ? '—' : Number(value).toLocaleString('pt-BR', {style:'currency', currency:'BRL'});
  }
  function quantity(value) {
    return Number(value || 0).toLocaleString('pt-BR', {maximumFractionDigits:3});
  }
  function escapeHtml(value) {
    return String(value ?? '').replace(/[&<>"']/g, character => ({
      '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'
    }[character]));
  }
  function showLoadError(error) {
    console.error('Erro ao carregar dados do BAR DA ELNA:', error);
    const message = escapeHtml(error?.message || 'Não foi possível carregar os dados. Tente atualizar.');
    ['productList','movementList','recentList'].forEach(id => {
      $(id).innerHTML = '<div class="empty">Falha ao carregar dados: ' + message + '</div>';
    });
    $('productCount').textContent = '—';
    $('stockCount').textContent = '—';
    $('movementCount').textContent = '—';
  }

  async function loadData() {
    if (!client) return;
    $('productList').textContent = 'Carregando produtos…';
    $('movementList').textContent = 'Carregando movimentações…';
    $('recentList').textContent = 'Carregando atividade…';

    try {
      const {data: products, error: productError} = await client
        .from('products')
        .select('id,name,category,unit,sale_price,active')
        .eq('active', true)
        .order('name');
      if (productError) throw productError;

      // Sem products(name): evita relacionamento ambíguo no PostgREST.
      const movements = [];
      const pageSize = 500;
      for (let offset = 0; ; offset += pageSize) {
        const {data, error} = await client
          .from('inventory_movements')
          .select('id,movement_type,quantity,occurred_at,source,product_id')
          .order('occurred_at', {ascending:false})
          .range(offset, offset + pageSize - 1);
        if (error) throw error;
        const page = data || [];
        movements.push(...page);
        if (page.length < pageSize) break;
      }

      const productById = new Map(products.map(product => [product.id, product]));
      const incoming = new Set(['purchase','adjustment_in','return']);
      const outgoing = new Set(['sale','own_use','loss','adjustment_out']);
      const stockByProduct = new Map(products.map(product => [product.id, 0]));
      movements.forEach(movement => {
        const sign = incoming.has(movement.movement_type) ? 1 :
          outgoing.has(movement.movement_type) ? -1 : 0;
        stockByProduct.set(
          movement.product_id,
          (stockByProduct.get(movement.product_id) || 0) + sign * Number(movement.quantity || 0)
        );
      });

      const totalStock = [...stockByProduct.values()].reduce((total, stock) => total + stock, 0);
      $('productCount').textContent = products.length.toLocaleString('pt-BR');
      $('stockCount').textContent = quantity(totalStock);
      $('movementCount').textContent = movements.length.toLocaleString('pt-BR');

      $('productList').innerHTML = products.length
        ? products.map(product => `
          <div class="item-row">
            <div><strong>${escapeHtml(product.name)}</strong><small>${escapeHtml(product.category)} · ${escapeHtml(product.unit)}</small></div>
            <div><strong>${money(product.sale_price)}</strong><small>${product.active ? 'Ativo' : 'Inativo'}</small></div>
          </div>`).join('')
        : '<div class="empty">Nenhum produto cadastrado.</div>';

      const movementHtml = movements.length
        ? movements.map(movement => {
          const product = productById.get(movement.product_id);
          const date = movement.occurred_at
            ? new Date(movement.occurred_at).toLocaleString('pt-BR')
            : 'Data não informada';
          return `
            <div class="item-row">
              <div><strong>${escapeHtml(product?.name || 'Produto não localizado')}</strong><small>${escapeHtml(movement.movement_type)} · ${escapeHtml(movement.source)}</small></div>
              <div><strong>${quantity(movement.quantity)}</strong><small>${escapeHtml(date)}</small></div>
            </div>`;
        }).join('')
        : '<div class="empty">Nenhuma movimentação registrada ainda.</div>';

      $('movementList').innerHTML = movementHtml;
      $('recentList').innerHTML = movementHtml;
    } catch (error) {
      showLoadError(error);
    }
  }

  async function syncSession() {
    if (!client) {
      $('connection').textContent = 'Configuração pendente';
      setMessage('Não foi possível conectar ao banco. Confira config.js.');
      return;
    }
    const {data:{session}, error} = await client.auth.getSession();
    if (error) {
      setMessage(error.message);
      return;
    }
    showApp(!!session);
    $('connection').textContent = navigator.onLine ? 'Conectado' : 'Offline';
    if (session) await loadData();
  }

  $('authForm').addEventListener('submit', async event => {
    event.preventDefault();
    if (!client) return;
    setMessage('Entrando…');
    const {error} = await client.auth.signInWithPassword({
      email:$('email').value,
      password:$('password').value
    });
    setMessage(error ? error.message : '');
    if (!error) await syncSession();
  });

  $('signupBtn').addEventListener('click', async () => {
    if (!client) return;
    const email = $('email').value, password = $('password').value;
    if (!email || password.length < 6) {
      setMessage('Informe e-mail e senha com pelo menos 6 caracteres.');
      return;
    }
    setMessage('Criando acesso…');
    const {error} = await client.auth.signUp({email,password});
    setMessage(error ? error.message : 'Cadastro solicitado. Se a confirmação por e-mail estiver ativa, verifique sua caixa de entrada.');
  });

  $('logoutBtn').addEventListener('click', async () => {
    if (client) await client.auth.signOut();
    showApp(false);
  });
  $('refreshBtn').addEventListener('click', loadData);
  $('addProductBtn').addEventListener('click', () => $('productForm').classList.remove('hidden'));
  $('cancelProductBtn').addEventListener('click', () => $('productForm').classList.add('hidden'));

  $('productForm').addEventListener('submit', async event => {
    event.preventDefault();
    if (!client) return;
    const {data:{user}, error:userError} = await client.auth.getUser();
    if (userError || !user) {
      alert('Sua sessão expirou. Entre novamente.');
      return;
    }
    const row = {
      owner_id:user.id,
      name:$('productName').value.trim(),
      category:$('productCategory').value,
      unit:$('productUnit').value.trim(),
      sale_price:$('salePrice').value === '' ? null : Number($('salePrice').value),
      purchase_price:$('purchasePrice').value === '' ? null : Number($('purchasePrice').value)
    };
    const {error} = await client.from('products').insert(row);
    if (error) {
      alert('Não foi possível salvar: ' + error.message);
      return;
    }
    event.target.reset();
    $('productUnit').value = 'unidade';
    $('productForm').classList.add('hidden');
    await loadData();
  });

  document.querySelectorAll('.tab').forEach(button => {
    button.addEventListener('click', () => {
      document.querySelectorAll('.tab').forEach(tab => tab.classList.toggle('active', tab === button));
      ['overview','products','movements'].forEach(key => {
        $(key + 'Panel').classList.toggle('hidden', button.dataset.tab !== key);
      });
    });
  });

  window.addEventListener('online', () => {
    $('connection').textContent = 'Conectado';
    syncSession();
  });
  window.addEventListener('offline', () => {$('connection').textContent = 'Offline';});
  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => navigator.serviceWorker.register('./sw.js').catch(console.error));
  }
  if (client) client.auth.onAuthStateChange(() => syncSession());
  syncSession();
})();
