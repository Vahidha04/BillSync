<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<!DOCTYPE html>
<html>
<head>
    <title>Add Product – BillSync</title>
  
    <style>
* { box-sizing: border-box; margin: 0; padding: 0; }

body {
    background: #f4f6f5;
    font-family: 'DM Sans', Arial, sans-serif;
    min-height: 100vh;
}

.top-header {
    background: #0a7e74;
    padding: 0 32px;
    height: 60px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    border-bottom: 3px solid #f0c040;
    box-shadow: 0 2px 8px rgba(10,126,116,0.2);
}
.brand { display: flex; align-items: center; gap: 10px; }
.brand-icon {
    width: 32px; height: 32px;
    background: #f0c040;
    border-radius: 7px;
    display: flex; align-items: center; justify-content: center;
}
.brand-name {
    font-family: 'Playfair Display', Georgia, serif;
    font-size: 20px; font-weight: 700;
    color: #ffffff; letter-spacing: 0.5px;
}
.brand-name span { color: #f0c040; }
.dash-btn {
    background: rgba(255,255,255,0.12);
    border: 1px solid rgba(255,255,255,0.25);
    color: #ffffff;
    padding: 8px 18px; border-radius: 6px;
    font-size: 13px; font-weight: 500;
    cursor: pointer; text-decoration: none;
    display: inline-flex; align-items: center; gap: 6px;
    transition: background 0.2s;
}
.dash-btn:hover { background: rgba(255,255,255,0.2); }

.page-body {
    display: flex;
    justify-content: center;
    padding: 40px 16px 60px;
}

.card {
    background: #ffffff;
    border: 1px solid #dde8e6;
    border-radius: 14px;
    width: 100%;
    max-width: 480px;
    overflow: hidden;
    box-shadow: 0 2px 12px rgba(10,126,116,0.08);
}
.card-header {
    background: linear-gradient(135deg, #0a7e74 0%, #085c55 100%);
    padding: 22px 28px 18px;
    border-bottom: 2px solid #f0c040;
}
.card-header h2 {
    font-family: 'Playfair Display', Georgia, serif;
    color: #fff; font-size: 18px; margin-bottom: 3px;
}
.card-header p { color: rgba(255,255,255,0.65); font-size: 12px; }
.card-body { padding: 24px 28px; }

.field-group { margin-bottom: 16px; }
.field-label {
    display: block;
    font-size: 11px; font-weight: 600;
    color: #6b8f8b; text-transform: uppercase;
    letter-spacing: 0.8px; margin-bottom: 6px;
}
.field-input {
    width: 100%;
    background: #f4f6f5;
    border: 1.5px solid #dde8e6;
    border-radius: 8px;
    padding: 10px 14px;
    color: #1a2e2c;
    font-size: 14px;
    font-family: 'DM Sans', Arial, sans-serif;
    outline: none;
    transition: border-color 0.2s, box-shadow 0.2s;
}
.field-input:focus {
    border-color: #0a7e74;
    box-shadow: 0 0 0 3px rgba(10,126,116,0.1);
    background: #fff;
}
.field-input::placeholder { color: #6b8f8b; }
select.field-input option { background: #fff; color: #1a2e2c; }

.divider { height: 1px; background: #dde8e6; margin: 4px 0 16px; }

.upload-zone {
    border: 1.5px dashed #dde8e6;
    border-radius: 8px;
    background: #f4f6f5;
    padding: 20px;
    text-align: center;
    cursor: pointer;
    transition: border-color 0.2s, background 0.2s;
    position: relative;
}
.upload-zone:hover { border-color: #0a7e74; background: #e8f5f3; }

.btn-submit {
    width: 100%; padding: 13px;
    background: #0a7e74;
    color: #fff; border: none;
    border-radius: 8px;
    font-size: 14px; font-weight: 600;
    font-family: 'DM Sans', Arial, sans-serif;
    cursor: pointer; margin-top: 8px;
    display: flex; align-items: center; justify-content: center; gap: 8px;
    transition: background 0.2s;
}
.btn-submit:hover { background: #085c55; }
.gold-dot {
    width: 6px; height: 6px;
    background: #f0c040; border-radius: 50%;
    display: inline-block; flex-shrink: 0;
}
</style>
</head>
<body>

    <!-- ── Header ── -->
    <header class="top-header">
        <div class="brand">
            <div class="brand-icon">
                🧾
            </div>
            <div>
                <div class="brand-name">BillSync</div>
                
            </div>
        </div>
        <a href="adminDashboard.jsp" class="dash-btn">
           📊
            Dashboard
        </a>
    </header>

    <!-- ── Page content ── -->
    <div class="page-body">
        <div class="card">
            <div class="card-header">
                <h2>Add New Product</h2>
                <p>Fill in the details below to add a product to inventory</p>
            </div>
            <div class="card-body">
                <form action="ProductServlet" method="post" enctype="multipart/form-data">
                    <input type="hidden" name="action" value="add">

                    <div class="field-group">
                        <label class="field-label">Product Name</label>
                        <input class="field-input" type="text" name="name" placeholder="e.g. Fresh Tomatoes" required>
                    </div>
<div class="card-body">
    <%-- Show duplicate error message --%>
    <% if ("duplicate".equals(request.getParameter("error"))) { %>
        <div style="background: rgba(255, 77, 77, 0.1); color: #ff4d4d; padding: 12px; border-radius: 6px; border: 1px solid #ff4d4d; margin-bottom: 20px; font-size: 14px;">
            ⚠️ <strong>Duplicate Product:</strong> An item with this name already exists in your inventory. 
            Please edit the existing item instead of adding a new one.
        </div>
    <% } %>

   <form action="ProductServlet" method="post" enctype="multipart/form-data">
        
</div>
                    <div class="row2">
                        <div class="field-group">
                            <label class="field-label">Price (₹)</label>
                            <input class="field-input" type="number" name="price" placeholder="0.00" step="0.01" min="0.01" required>
                        </div>
                        <div class="field-group">
                            <label class="field-label">Category</label>
                            <select class="field-input" name="category" required>
                                <option value="" disabled selected>Select category</option>
                                <option value="Vegetables">Vegetables</option>
                                <option value="Fruits">Fruits</option>
                                <option value="Non-Veg">Non-Veg</option>
                                <option value="Milk">Milk &amp; Dairy</option>
                            </select>
                        </div>
                    </div>

                    <div class="divider"></div>

                    <div class="field-group">
                        <label class="field-label">Quantity &amp; Unit</label>
                        <div style="display:flex; gap:10px;">
                            <input class="field-input" type="number" name="quantity" placeholder="0" min="0" style="flex:2;" required>
                            <select class="field-input" name="unit" style="flex:1;" required>
                                <option value="kg">kg</option>
                                <option value="ltr">ltr</option>
                                <option value="piece" selected>piece</option>
                                <option value="gms">gms</option>
                            </select>
                        </div>
                    </div>

                    <div class="field-group">
                        <label class="field-label">Product Image</label>
                        <div class="upload-zone">
                            <input type="file" name="image" accept="image/*" required>
                            <div class="upload-icon">
                                <svg width="18" height="18" viewBox="0 0 18 18" fill="none">
                                    <path d="M9 12V4M9 4L6 7M9 4l3 3" stroke="#0a7e74" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
                                    <path d="M3 14h12" stroke="#0a7e74" stroke-width="1.5" stroke-linecap="round"/>
                                </svg>
                            </div>
                            <div class="upload-text"><span>Click to upload</span> or drag &amp; drop</div>
                            <div style="font-size:11px; color:#444; margin-top:4px;">PNG, JPG up to 5MB</div>
                        </div>
                    </div>

                    <button type="submit" class="btn-submit">
                        <span class="gold-dot"></span>
                        Save Product
                    </button>
                </form>
            </div>
        </div>
    </div>

</body>
</html>