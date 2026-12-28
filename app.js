(() => {
  const $ = (id) => document.getElementById(id);
  const cfg = window.BAR_CONFIG || {};
  const ready = window.supabase && cfg.SUPABASE_URL && cfg.SUPABASE_ANON_KEY;
  const client = ready ? window.supabase.createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY) : null;
  const authView=$('authView'), appView=$('appView'), authMessage=$('authMessage');
  $('today').textContent = new Intl.DateTimeFormat('pt-BR',{dateStyle:'full'}).format(new Date());
  const setMessage=(m)=>authMessage.textContent=m;
  function showApp(on){authView.classList.toggle('hidden',on);appView.classList.toggle('hidden',!on);$('logoutBtn').classList.toggle('hidden',!on)}
  function money(v){return v==null?'—':Number(v).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})}
  async function loadData(){
    if(!client)return;
    const {data:products,error:pErr}=await client.from('products').select('id,name,category,unit,sale_price,active').eq('active',true).order('name');
    const {data:moves,error:mErr}=await client.from('inventory_movements').select('id,movement_type,quantity,occurred_at,source,product_id,products(name)').order('occurred_at',{ascending:false}).limit(8);
    if(pErr||mErr){console.error(pErr||mErr);return}
    $('productCount').textContent=products.length;
    $('stockCount').textContent='—'; // Estoque físico só após auditoria confirmada e cálculo validado.
    $('movementCount').textContent=moves.length;
    $('productList').innerHTML=products.length?products.map(p=>`<div class="item-row"><div><strong>${escapeHtml(p.name)}</strong><small>${escapeHtml(p.category)} · ${escapeHtml(p.unit)}</small></div><div><strong>${money(p.sale_price)}</strong><small>${p.active?'Ativo':'Inativo'}</small></div></div>`).join(''):'<div class="empty">Nenhum produto cadastrado. Use “Novo produto” para começar.</div>';
    const movementHtml=moves.length?moves.map(m=>`<div class="item-row"><div><strong>${escapeHtml(m.products?.name||'Produto')}</strong><small>${escapeHtml(m.movement_type)} · ${escapeHtml(m.source)}</small></div><div><strong>${Number(m.quantity).toLocaleString('pt-BR')}</strong><small>${new Date(m.occurred_at).toLocaleString('pt-BR')}</small></div></div>`).join(''):'<div class="empty">Nenhuma movimentação registrada ainda.</div>';
    $('movementList').innerHTML=movementHtml;$('recentList').innerHTML=movementHtml;
  }
  function escapeHtml(s){return String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))}
  async function syncSession(){if(!client){$('connection').textContent='Configuração pendente';setMessage('Não foi possível conectar ao banco. Confira config.js.');return}const {data:{session}}=await client.auth.getSession();showApp(!!session);$('connection').textContent=navigator.onLine?'Conectado':'Offline';if(session)await loadData()}
  $('authForm').addEventListener('submit',async e=>{e.preventDefault();if(!client)return;setMessage('Entrando…');const {error}=await client.auth.signInWithPassword({email:$('email').value,password:$('password').value});setMessage(error?error.message:'');if(!error)await syncSession()});
  $('signupBtn').addEventListener('click',async()=>{if(!client)return;const email=$('email').value,password=$('password').value;if(!email||password.length<6){setMessage('Informe e-mail e senha com pelo menos 6 caracteres.');return}setMessage('Criando acesso…');const {error}=await client.auth.signUp({email,password});setMessage(error?error.message:'Cadastro solicitado. Se a confirmação por e-mail estiver ativa, verifique sua caixa de entrada.')});
  $('logoutBtn').addEventListener('click',async()=>{await client.auth.signOut();showApp(false)});
  $('refreshBtn').addEventListener('click',loadData);
  $('addProductBtn').addEventListener('click',()=>$('productForm').classList.remove('hidden'));
  $('cancelProductBtn').addEventListener('click',()=>$('productForm').classList.add('hidden'));
  $('productForm').addEventListener('submit',async e=>{e.preventDefault();if(!client)return;const {data:{user}}=await client.auth.getUser();const row={owner_id:user.id,name:$('productName').value.trim(),category:$('productCategory').value,unit:$('productUnit').value.trim(),sale_price:$('salePrice').value===''?null:Number($('salePrice').value),purchase_price:$('purchasePrice').value===''?null:Number($('purchasePrice').value)};const {error}=await client.from('products').insert(row);if(error){alert('Não foi possível salvar: '+error.message);return}e.target.reset();$('productUnit').value='unidade';$('productForm').classList.add('hidden');await loadData()});
  document.querySelectorAll('.tab').forEach(btn=>btn.addEventListener('click',()=>{document.querySelectorAll('.tab').forEach(b=>b.classList.toggle('active',b===btn));['overview','products','movements'].forEach(k=>$(k+'Panel').classList.toggle('hidden',btn.dataset.tab!==k))}));
  window.addEventListener('online',()=>{$('connection').textContent='Conectado';syncSession()});window.addEventListener('offline',()=>$('connection').textContent='Offline');
  if('serviceWorker' in navigator)window.addEventListener('load',()=>navigator.serviceWorker.register('./sw.js').catch(console.error));
  if(client)client.auth.onAuthStateChange(()=>syncSession());syncSession();
})();
