(() => {
  const translations = {
    "Language": ["Langue", "Ururimi"],
    "Sign In": ["Connexion", "Injira"],
    "Sign In →": ["Se connecter →", "Injira →"],
    "Create Customer Account": ["Créer un compte client", "Fungura konti y'umukiriya"],
    "Create Account": ["Créer le compte", "Fungura konti"],
    "Full name": ["Nom complet", "Amazina yose"],
    "Username": ["Nom d’utilisateur", "Izina ukoresha"],
    "Password": ["Mot de passe", "Ijambobanga"],
    "Confirm password": ["Confirmer le mot de passe", "Emeza ijambobanga"],
    "Sign out": ["Se déconnecter", "Sohoka"],
    "Signed in as": ["Connecté en tant que", "Winjiye nka"],
    "Products": ["Produits", "Ibicuruzwa"],
    "Shop products": ["Nos produits", "Gura ibicuruzwa"],
    "Search products": ["Rechercher des produits", "Shakisha ibicuruzwa"],
    "e.g. desk lamp": ["Ex. : lampe de bureau", "Urugero: itara ryo ku meza"],
    "My account": ["Mon compte", "Konti yanjye"],
    "Seller account": ["Compte vendeur", "Konti y'umucuruzi"],
    "Customers": ["Clients", "Abakiriya"],
    "Orders": ["Commandes", "Komande"],
    "My Orders": ["Mes commandes", "Komande zanjye"],
    "My orders": ["Mes commandes", "Komande zanjye"],
    "All orders": ["Toutes les commandes", "Komande zose"],
    "Inventory Report": ["Rapport de stock", "Raporo y'ububiko"],
    "Seller Reviews": ["Évaluation des vendeurs", "Isuzuma ry'abacuruzi"],
    "Open review flags": ["Signalements ouverts", "Ibibazo biri gusuzumwa"],
    "Shopping cart": ["Panier", "Agaseke k'ibicuruzwa"],
    "Your cart is empty.": ["Votre panier est vide.", "Agaseke kawe nta bicuruzwa karimo."],
    "Quantity": ["Quantité", "Umubare"],
    "Total": ["Total", "Igiteranyo"],
    "Place order": ["Passer la commande", "Tanga komande"],
    "Remove": ["Retirer", "Kuramo"],
    "Available": ["En stock", "Kirahari"],
    "Out of stock": ["Rupture de stock", "Nta bicuruzwa bisigaye"],
    "No photo": ["Aucune photo", "Nta foto"],
    "No matching products.": ["Aucun produit trouvé.", "Nta bicuruzwa bibonetse."],
    "No orders yet.": ["Aucune commande pour le moment.", "Nta komande iraboneka."],
    "Confirm received": ["Confirmer la réception", "Emeza ko wakiriye"],
    "Mark shipped": ["Marquer comme expédiée", "Emeza ko byoherejwe"],
    "Mark delivered": ["Marquer comme livrée", "Emeza ko byagejejwe ku mukiriya"],
    "Cancel order": ["Annuler la commande", "Hagarika komande"],
    "PLACED": ["Commandée", "Yatanzwe"],
    "SHIPPED": ["Expédiée", "Yoherejwe"],
    "DELIVERED": ["Livrée", "Yagejejwe ku mukiriya"],
    "RECEIVED": ["Réception confirmée", "Yakirijwe"],
    "CANCELLED": ["Annulée", "Yahagaritswe"],
    "Product": ["Produit", "Igicuruzwa"],
    "Price": ["Prix", "Igiciro"],
    "Availability": ["Disponibilité", "Kuba igicuruzwa gihari"],
    "Current stock": ["Stock actuel", "Stock ihari"],
    "Goods in and out": ["Entrées et sorties de stock", "Ibyinjiye n'ibyasohotse"],
    "Customer order dates": ["Dates des commandes clients", "Amatariki ya komande z'abakiriya"],
    "From date": ["Date de début", "Itariki yo gutangira"],
    "To date": ["Date de fin", "Itariki yo kurangiza"],
    "Apply dates": ["Appliquer les dates", "Koresha amatariki"],
    "Add stock": ["Ajouter du stock", "Ongera stock"],
    "Desk lamp": ["Lampe de bureau", "Itara ryo ku meza"],
    "Laptop stand": ["Support pour ordinateur portable", "Agatereko ka mudasobwa"],
    "Travel mug": ["Mug de voyage", "Igikombe cyo mu rugendo"],
    "Wireless mouse": ["Souris sans fil", "Imbeba ya mudasobwa idafite umugozi"],
    "Compact keyboard": ["Clavier compact", "Mwandikisho nto"],
    "USB-C charger": ["Chargeur USB-C", "Sharijeri ya USB-C"],
    "Notebook set": ["Lot de carnets", "Amakayi"],
    "Canvas backpack": ["Sac à dos en toile", "Isakoshi yo mu mugongo"],
    "Insulated water bottle": ["Gourde isotherme", "Icupa ribika ubushyuhe cyangwa ubukonje"],
    "Phone stand": ["Support de téléphone", "Agatereko ka telefoni"],
    "Welcome to Olist Online Shop": ["Bienvenue sur Olist Online Shop", "Murakaza neza kuri Olist Online Shop"],
    "All": ["Tout", "Byose"],
    "Office": ["Bureau", "Ibiro"],
    "Electronics": ["Électronique", "Ibikoresho by'ikoranabuhanga"],
    "Travel": ["Voyage", "Urugendo"]
  };

  const picker = document.getElementById("shop-language");
  const cards = Array.from(document.querySelectorAll(".card"));
  const search = document.getElementById("product-search");
  const noResults = document.getElementById("no-results");
  const cartList = document.getElementById("cart-items");
  let category = "All";

  // Remember the English text of every label so it can be translated back.
  const textNodes = [];
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (walker.nextNode()) {
    const node = walker.currentNode;
    if (!node.parentElement.closest("script, select, #cart-items")) textNodes.push([node, node.nodeValue]);
  }

  const translate = (text) =>
    picker.value === "en" || !translations[text] ? text : translations[text][picker.value === "fr" ? 0 : 1];
  const money = (cents) => "R$ " + (cents / 100).toFixed(2);

  function updateCart() {
    if (!cartList) return;
    cartList.replaceChildren();
    let total = 0, count = 0;
    for (const card of cards) {
      const input = card.querySelector("input[type=number]");
      const quantity = Number(input.value);
      if (!input.validity.valid || quantity < 1) continue;
      const cost = Number(card.dataset.cents) * quantity;
      total += cost;
      count += quantity;
      const item = document.createElement("li");
      const label = document.createElement("span");
      label.textContent = `${card.querySelector("h3").textContent} × ${quantity} · ${money(cost)}`;
      const remove = document.createElement("button");
      remove.type = "button";
      remove.textContent = translate("Remove");
      remove.addEventListener("click", () => { input.value = "0"; updateCart(); });
      item.append(label, remove);
      cartList.append(item);
    }
    document.getElementById("cart-empty").hidden = count > 0;
    document.getElementById("cart-total").textContent = money(total);
    document.getElementById("cart-order").disabled = count === 0;
  }

  function filterProducts() {
    if (!noResults) return;
    const query = search.value.trim().toLowerCase();
    let matches = 0;
    for (const card of cards) {
      const shown = (category === "All" || card.dataset.category === category) &&
        (card.dataset.name.includes(query) || card.querySelector("h3").textContent.toLowerCase().includes(query));
      card.hidden = !shown;
      if (shown) matches++;
    }
    noResults.hidden = matches > 0;
  }

  function applyLanguage() {
    document.documentElement.lang = picker.value;
    for (const [node, original] of textNodes) {
      const key = original.trim();
      if (translations[key]) node.nodeValue = original.replace(key, translate(key));
    }
    if (search) search.placeholder = translate("e.g. desk lamp");
    filterProducts();
    updateCart();
  }

  for (const button of document.querySelectorAll("[data-step]")) {
    button.addEventListener("click", () => {
      const input = button.parentElement.querySelector("input");
      input.value = Math.min(99, Math.max(0, (Number(input.value) || 0) + Number(button.dataset.step)));
      updateCart();
    });
  }
  for (const chip of document.querySelectorAll(".chip")) {
    chip.addEventListener("click", () => {
      category = chip.dataset.category;
      for (const other of document.querySelectorAll(".chip")) other.setAttribute("aria-pressed", other === chip);
      filterProducts();
    });
  }
  for (const card of cards) card.querySelector("input")?.addEventListener("input", updateCart);
  search?.addEventListener("input", filterProducts);

  try {
    const saved = localStorage.getItem("olist-language");
    if (["en", "fr", "rw"].includes(saved)) picker.value = saved;
  } catch (error) {}
  picker.addEventListener("change", () => {
    try { localStorage.setItem("olist-language", picker.value); } catch (error) {}
    applyLanguage();
  });
  applyLanguage();
})();
