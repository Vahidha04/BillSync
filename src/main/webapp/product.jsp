<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.ProductDAO" %>
<%@ page import="com.sibs.model.Product" %>
<%@ page import="java.util.*" %>

<%
boolean isLoggedIn = session.getAttribute("customerId") != null;
boolean loggedIn = (session.getAttribute("userId") != null);

ProductDAO pDao = new ProductDAO();
List<Product> products = pDao.getAllProducts();
%>

<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<title>Products</title>

<style>
body{
  font-family:Arial;
  background:#f5f5f5;
  margin:0;
}

/* HEADER */
.topbar{
  background:#ffffff;
  color:#222;
  padding:14px 25px;
  display:flex;
  justify-content:space-between;
  align-items:center;
  border-bottom:2px solid #FFD814;
  box-shadow:0 2px 6px rgba(0,0,0,0.05);
}
.topbar h2{
  font-weight:700;
}
.topbar a{
  background:#FFD814;
  padding:6px 12px;
  border-radius:6px;
  color:#111;
  text-decoration:none;
  font-weight:600;
}
.topbar a:hover{
  background:#f7ca00;
}

/* GRID */
.shop-grid{
  display:grid;
  grid-template-columns:repeat(auto-fill,minmax(200px,1fr));
  gap:20px;
  padding:25px;
}

/* CARD */
.product-card{
  background:#fff;
  border-radius:14px;
  border:1px solid #eee;
  overflow:hidden;
  transition:all .25s ease;
}
.product-card:hover{
  transform:translateY(-4px);
  box-shadow:0 6px 18px rgba(0,0,0,0.12);
}

/* IMAGE */
.img-wrap{
  height:150px;
  background:#fafafa;
  display:flex;
  align-items:center;
  justify-content:center;
  border-bottom:1px solid #eee;
}
.img-wrap img{
  max-width:90%;
  max-height:90%;
}

/* INFO */
.p-info{
  padding:12px;
}
.p-title{
  font-size:16px;
  font-weight:700;
  margin-bottom:6px;
  color:#333;
}

/* PRICE */
.p-price-row{
  font-size:18px;
  font-weight:800;
  color:#d63031;
  display:flex;
  align-items:center;
  gap:6px;
}
.p-price-row span{
  font-size:12px;
  color:#777;
}

/* QTY */
.qty-control{
  display:flex;
  justify-content:space-between;
  align-items:center;
  background:#f3f3f3;
  border-radius:6px;
  margin:8px 0;
  padding:2px;
}
.qty-control button{
  background:#ddd;
  width:30px;
}

/* BUTTONS */
button{
  cursor:pointer;
  border:none;
  padding:8px;
  width:100%;
  border-radius:6px;
  font-weight:600;
}
.add{
  background:#FFD814;
}
.add:hover{
  background:#f7ca00;
}
.buy{
  background:#ff6600;
  color:#fff;
  margin-top:6px;
}
.buy:hover{
  background:#e65c00;
}
</style>
</head>

<body>

<div class="topbar">
  <h2>🛒 BillSync Products</h2>
  <% if(isLoggedIn){ %>
    <a href="customerDashboard.jsp">Dashboard</a>
  <% } else { %>
    <a href="login.jsp">Login</a>
  <% } %>
</div>

<div class="shop-grid">

<% for(Product p : products) { %>

<div class="product-card">

  <div class="img-wrap">
    <img src="<%= request.getContextPath() %>/uploads/food/<%= p.getImagePath() %>"
         onerror="this.src='https://via.placeholder.com/150'">
  </div>

  <div class="p-info">

    <div class="p-title"><%= p.getProductName() %></div>

    <!-- PRICE WITH DISCOUNT -->
    <div class="p-price-row">
    <%
        double original = p.getPrice();
        double discount = p.getDiscount();
        double finalPrice = original - (original * discount / 100);
    %>

    ₹<%= String.format("%.2f", finalPrice) %>

    <% if(discount > 0){ %>
        <span style="text-decoration:line-through;color:#888;">
            ₹<%= original %>
        </span>
        <span style="color:green;font-size:12px;">
            (<%= discount %>% OFF)
        </span>
    <% } %>

    <span>/ <%= p.getUnit() %></span>
    </div>

    <!-- QTY -->
    <div class="qty-control">
      <button onclick="changeQty(<%= p.getId() %>,-1)">-</button>
      <input id="qty_<%= p.getId() %>" value="1" readonly style="width:30px;text-align:center;">
      <button onclick="changeQty(<%= p.getId() %>,1)">+</button>
    </div>

    <!-- CART -->
   

<!-- CART -->
<form action="CartServlet" method="post">
  <input type="hidden" name="action" value="add">

  <input type="hidden" name="id" value="<%= p.getId() %>">
  <input type="hidden" name="name" value="<%= p.getProductName() %>">
  <input type="hidden" name="price" value="<%= finalPrice %>">  <!-- ✅ FIX -->
  <input type="hidden" name="image" value="<%= p.getImagePath() %>">
  <input type="hidden" name="qty" id="cart_qty_<%= p.getId() %>" value="1">

  <button type="button" class="add"
    onclick="handleCart(<%= p.getId() %>, this.form)">
    Add to Cart
  </button>
</form>

<!-- BUY -->
<form action="BuyNowServlet" method="post">
  <input type="hidden" name="id" value="<%= p.getId() %>">
  <input type="hidden" name="name" value="<%= p.getProductName() %>">
  <input type="hidden" name="price" value="<%= finalPrice %>">  <!-- ✅ FIX -->
  <input type="hidden" name="image" value="<%= p.getImagePath() %>">
  <input type="hidden" name="qty" id="buy_qty_<%= p.getId() %>" value="1">

  <button type="button" class="buy"
    onclick="handleBuy(<%= p.getId() %>, this.form)">
    Buy Now
  </button>
</form>

   
  </div>

</div>

<% } %>

</div>

<script>
let userIsLoggedIn = <%= isLoggedIn %>;
function changeQty(id, d){
  let el = document.getElementById("qty_"+id);
  let v = parseInt(el.value) + d;
  if(v<1) v=1;
  el.value = v;
}

function handleCart(id, form) {
    if (!userIsLoggedIn) {
        // Redirects to homepage if not logged in
        window.location.href = "homepage.jsp?redirect=products";
        return;
    }
    
    // Update the hidden input in the specific form before submitting
    const qtyValue = document.getElementById("qty_" + id).value;
    document.getElementById("cart_qty_" + id).value = qtyValue;
    
    form.submit();
}
function handleBuy(id, form) {
    if (!userIsLoggedIn) {
        window.location.href = "homepage.jsp?redirect=products";
        return;
    }

    const qtyValue = document.getElementById("qty_" + id).value;
    document.getElementById("buy_qty_" + id).value = qtyValue;
    
    form.submit();
}</script>

</body>
</html>