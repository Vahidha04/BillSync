<%@ page import="java.util.List" %>
<%@ page import="com.sibs.dao.ProductDAO" %>
<%@ page import="com.sibs.model.Product" %>
<%@ page contentType="text/html;charset=UTF-8" language="java" %>

<!DOCTYPE html>
<html>
<head>
<title>Product Inventory – BillSync</title>
<style>
* { box-sizing: border-box; margin: 0; padding: 0; }

body {
    background: #f4f6f5;
    font-family: 'DM Sans', Arial, sans-serif;
    min-height: 100vh;
}

.top-header {
    background: #0a7e74; padding: 0 32px; height: 60px;
    display: flex; align-items: center; justify-content: space-between;
    border-bottom: 3px solid #f0c040;
    box-shadow: 0 2px 8px rgba(10,126,116,0.2);
}
.brand-name {
    font-family: 'Playfair Display', Georgia, serif;
    font-size: 20px; font-weight: 700; color: #ffffff;
}
.brand-name span { color: #f0c040; }
.dash-btn {
    color: rgba(255,255,255,0.85); text-decoration: none; font-size: 13px;
    font-weight: 500; padding: 7px 16px; border: 1px solid rgba(255,255,255,0.3);
    border-radius: 6px; transition: background .2s;
}
.dash-btn:hover { background: rgba(255,255,255,0.12); color: #fff; }

.filter-bar {
    display: flex; justify-content: space-between; align-items: center;
    padding: 16px 32px; flex-wrap: wrap; gap: 12px;
    background: #e8f5f3; border-bottom: 1px solid #dde8e6;
}
.search-wrap { position: relative; width: 250px; }
.search-wrap input {
    width: 100%; padding: 9px 12px 9px 34px;
    border-radius: 8px; border: 1.5px solid #dde8e6;
    background: #fff; color: #1a2e2c; outline: none;
    font-family: 'DM Sans', Arial, sans-serif; font-size: 14px;
    transition: border-color .2s;
}
.search-wrap input:focus { border-color: #0a7e74; box-shadow: 0 0 0 3px rgba(10,126,116,0.1); }
.s-ico { position: absolute; left: 10px; top: 50%; transform: translateY(-50%); color: #6b8f8b; }

.cat-btn {
    padding: 7px 14px; border-radius: 20px;
    border: 1.5px solid #dde8e6; background: #fff;
    color: #3d5c58; cursor: pointer; font-family: 'DM Sans', Arial, sans-serif;
    font-size: 13px; font-weight: 500; transition: .2s;
}
.cat-btn.active, .cat-btn:hover { background: #0a7e74; color: #fff; border-color: #0a7e74; }

.content { padding: 24px 32px; }

.tbl-wrap {
    background: #fff; border-radius: 12px; overflow: hidden;
    border: 1px solid #dde8e6; box-shadow: 0 2px 12px rgba(10,126,116,0.08);
}
.tbl-head, .tbl-row {
    display: grid;
    grid-template-columns: 60px 1.5fr 120px 100px 80px 80px 160px;
    padding: 12px 20px; align-items: center;
}
.tbl-head {
    background: #0a7e74; color: #fff;
    font-size: 11px; text-transform: uppercase;
    letter-spacing: .07em; font-weight: 700;
}
.tbl-row { border-bottom: 1px solid #dde8e6; color: #3d5c58; }
.tbl-row:last-child { border-bottom: none; }
.tbl-row:hover { background: #e8f5f3; }

.img-box { width: 50px; height: 50px; }
.img-box img {
    width: 100%; height: 100%; object-fit: cover;
    border-radius: 7px; border: 1px solid #dde8e6;
}

.btn-edit {
    background: #0a7e74; color: #fff; padding: 5px 10px;
    text-decoration: none; border-radius: 6px; font-size: 12px; font-weight: 600;
    transition: background .2s;
}
.btn-edit:hover { background: #085c55; }
.btn-del {
    background: #e05050; color: #fff; padding: 5px 10px;
    text-decoration: none; border-radius: 6px; font-size: 12px; font-weight: 600;
    transition: background .2s;
}
.btn-del:hover { background: #c0392b; }

.low-stock { font-size: 11px; color: #e6a817; font-weight: 700;
  background: #fff3cd; border: 1px solid #f0c040;
  border-radius: 10px; padding: 2px 7px; display: inline-block; }
.btn-soldout { background: #e0e0e0; color: #888; border: none;
  padding: 5px 10px; border-radius: 6px; font-size: 12px; cursor: not-allowed; }
.btn-addcart { background: #f0c040; color: #1a2e2c; border: none;
  padding: 5px 10px; border-radius: 6px; font-size: 12px; font-weight: 700; cursor: pointer; }
.btn-addcart:hover { background: #c9a020; color: #fff; }
</style>

</head>
<body>

<header class="top-header">
    <div class="brand-name">BillSync</div>
    <a href="adminDashboard.jsp" class="dash-btn">Dashboard</a>
</header>

<!-- FILTER -->
<div class="filter-bar">
    <div class="search-wrap">
        <span class="s-ico">🔍</span>
        <input type="text" id="prodSearch" placeholder="Search..." onkeyup="filterProducts()">
    </div>

    <div>
        <button class="cat-btn active" onclick="filterByCategory('All',this)">All</button>
        <button class="cat-btn" onclick="filterByCategory('Vegetables',this)">Vegetables</button>
        <button class="cat-btn" onclick="filterByCategory('Fruits',this)">Fruits</button>
        <button class="cat-btn" onclick="filterByCategory('Non-Veg',this)">Non-Veg</button>
        <button class="cat-btn" onclick="filterByCategory('Milk',this)">Milk</button>
    </div>
</div>

<div class="content">

<div class="tbl-wrap">

<div class="tbl-head">
    <span>Image</span>
    <span>Name</span>
    <span>Category</span>
    <span>Price</span>
    <span>Qty</span>
    <span>Unit</span>
    <span>Action</span>
</div>

<%
ProductDAO dao = new ProductDAO();
List<Product> products = dao.getAllProducts();

for(Product p : products){
%>

<div class="tbl-row product-row" data-category="<%= p.getCategory() %>">

    <div class="img-box">
        <img src="<%= request.getContextPath() %>/uploads/food/<%= p.getImagePath() %>">
    </div>

    <div class="p-name"><%= p.getProductName() %></div>

    <div><%= p.getCategory() %></div>

    <div>₹<%= p.getPrice() %></div>

    <div><%= p.getQuantity() %></div>

    <div><%= p.getUnit() %></div>
<div>
    <a href="ProductServlet?action=edit&id=<%= p.getId() %>" class="btn-edit">✍🏻Edit</a>
    <a href="ProductServlet?action=delete&id=<%= p.getId() %>" class="btn-del">🗑️Delete</a>

    <br><br>
<% if (p.getQuantity() <= 0) { %>
        <button class="btn-soldout" disabled>🚫 Sold Out</button>
    <% } else if (p.getQuantity() <= 5) { %>
        <span class="low-stock">⚠️ Low Stock: <%= (int)p.getQuantity() %></span>
    <% } else { %>
        <span style="color: #0a7e74; font-size: 11px; font-weight: bold;">In Stock</span>
    <% } %>
</div>

</div>

<% } %>

</div>
</div>

<!-- SCRIPT -->
<script>
let selectedCategory = 'All';

function filterByCategory(category, btn) {
    selectedCategory = category;

    document.querySelectorAll('.cat-btn').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');

    filterProducts();
}

function filterProducts() {
    let search = document.getElementById("prodSearch").value.toLowerCase();

    document.querySelectorAll(".product-row").forEach(row => {
        let name = row.querySelector(".p-name").textContent.toLowerCase();
        let cat = row.dataset.category;

        let matchName = name.includes(search);
        let matchCat = selectedCategory === 'All' || cat === selectedCategory;

        row.style.display = (matchName && matchCat) ? "" : "none";
    });
}
</script>

</body>
</html>