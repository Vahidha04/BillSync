<%@ page import="com.sibs.model.Product" %>
<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%
    Product p = (Product) request.getAttribute("product");
    if (p == null) {
        response.sendRedirect("viewProducts.jsp");
        return;
    }
%>
<!DOCTYPE html>
<html>
<head>
    <title>Edit Product – BillSync</title>
  <style>
* { box-sizing: border-box; margin: 0; padding: 0; }

body {
    background: #f4f6f5;
    font-family: 'DM Sans', Arial, sans-serif;
    min-height: 100vh;
}

.top-header {
    background: #0a7e74;
    padding: 0 32px; height: 60px;
    display: flex; align-items: center; justify-content: space-between;
    border-bottom: 3px solid #f0c040;
    box-shadow: 0 2px 8px rgba(10,126,116,0.2);
}
.brand { display: flex; align-items: center; gap: 10px; }
.brand-icon {
    width: 32px; height: 32px; background: #f0c040; border-radius: 7px;
    display: flex; align-items: center; justify-content: center;
}
.brand-name {
    font-family: 'Playfair Display', Georgia, serif;
    font-size: 20px; font-weight: 700; color: #ffffff; letter-spacing: 0.5px;
}
.brand-name span { color: #f0c040; }
.dash-btn {
    background: rgba(255,255,255,0.12); border: 1px solid rgba(255,255,255,0.25);
    color: #ffffff; padding: 8px 18px; border-radius: 6px;
    font-size: 13px; font-weight: 500; cursor: pointer; text-decoration: none;
    display: inline-flex; align-items: center; gap: 6px; transition: background 0.2s;
}
.dash-btn:hover { background: rgba(255,255,255,0.2); }

.page-body {
    display: flex; justify-content: center; padding: 40px 16px 60px;
}

.card {
    background: #ffffff; border: 1px solid #dde8e6;
    border-radius: 14px; width: 100%; max-width: 520px;
    overflow: hidden; box-shadow: 0 2px 12px rgba(10,126,116,0.08);
}
.card-header {
    background: linear-gradient(135deg, #0a7e74 0%, #085c55 100%);
    padding: 22px 28px 18px; border-bottom: 2px solid #f0c040;
}
.card-header h2 {
    font-family: 'Playfair Display', Georgia, serif;
    color: #fff; font-size: 18px; margin-bottom: 3px;
}
.card-header p { color: rgba(255,255,255,0.65); font-size: 12px; }
.card-body { padding: 24px 28px; }

.field-group { margin-bottom: 16px; }
.field-label {
    display: block; font-size: 11px; font-weight: 600;
    color: #6b8f8b; text-transform: uppercase; letter-spacing: 0.8px; margin-bottom: 6px;
}
.field-input {
    width: 100%; background: #f4f6f5; border: 1.5px solid #dde8e6;
    border-radius: 8px; padding: 10px 14px; color: #1a2e2c;
    font-size: 14px; font-family: 'DM Sans', Arial, sans-serif;
    outline: none; transition: border-color 0.2s, box-shadow 0.2s;
}
.field-input:focus {
    border-color: #0a7e74; box-shadow: 0 0 0 3px rgba(10,126,116,0.1); background: #fff;
}
.field-input::placeholder { color: #6b8f8b; }
select.field-input option { background: #fff; color: #1a2e2c; }

.row2 { display: flex; gap: 12px; }
.row2 .field-group { flex: 1; }
.divider { height: 1px; background: #dde8e6; margin: 4px 0 16px; }

.img-preview-wrap {
    display: flex; align-items: center; gap: 14px; padding: 12px;
    background: #f4f6f5; border: 1px solid #dde8e6; border-radius: 8px; margin-bottom: 8px;
}
.img-preview {
    width: 60px; height: 60px; border-radius: 8px; object-fit: cover;
    border: 1px solid #dde8e6; background: #e8f5f3; flex-shrink: 0;
}
.img-info { font-size: 12px; color: #6b8f8b; line-height: 1.7; }
.img-info span { color: #0a7e74; font-weight: 600; }

.upload-zone {
    border: 1.5px dashed #dde8e6; border-radius: 8px; background: #f4f6f5;
    padding: 16px; text-align: center; cursor: pointer;
    transition: border-color 0.2s, background 0.2s; position: relative;
}
.upload-zone:hover { border-color: #0a7e74; background: #e8f5f3; }
.upload-zone input[type="file"] { position: absolute; inset: 0; opacity: 0; cursor: pointer; }
.upload-icon {
    width: 32px; height: 32px; background: rgba(10,126,116,0.1); border-radius: 7px;
    display: flex; align-items: center; justify-content: center; margin: 0 auto 6px;
}
.upload-text { font-size: 13px; color: #6b8f8b; }
.upload-text span { color: #0a7e74; font-weight: 500; }
.upload-hint { font-size: 11px; color: #6b8f8b; margin-top: 3px; }

.btn-row { display: flex; gap: 10px; margin-top: 20px; }
.btn-submit {
    flex: 1; padding: 13px; background: #0a7e74; color: #fff; border: none;
    border-radius: 8px; font-size: 14px; font-weight: 600;
    font-family: 'DM Sans', Arial, sans-serif; cursor: pointer;
    display: flex; align-items: center; justify-content: center; gap: 8px; transition: background 0.2s;
}
.btn-submit:hover { background: #085c55; }
.btn-cancel {
    padding: 13px 20px; background: #fff; color: #6b8f8b;
    border: 1.5px solid #dde8e6; border-radius: 8px;
    font-size: 14px; font-weight: 500; font-family: 'DM Sans', Arial, sans-serif;
    cursor: pointer; text-decoration: none;
    display: flex; align-items: center; justify-content: center; transition: all 0.2s;
}
.btn-cancel:hover { border-color: #0a7e74; color: #0a7e74; }
.gold-dot {
    width: 6px; height: 6px; background: #f0c040;
    border-radius: 50%; display: inline-block; flex-shrink: 0;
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
                <h2>Edit Product</h2>
                <p>Update the details below and save your changes</p>
            </div>
            <div class="card-body">
                <form action="ProductServlet" method="post" enctype="multipart/form-data">
                    <input type="hidden" name="action" value="update">
                    <input type="hidden" name="id" value="<%= p.getId() %>">
                    <input type="hidden" name="existingImage" value="<%= p.getImagePath() %>">

                    <div class="field-group">
                        <label class="field-label">Product Name</label>
                        <input class="field-input" type="text" name="name"
                               value="<%= p.getProductName() %>" required>
                    </div>

                    <div class="row2">
                        <div class="field-group">
                            <label class="field-label">Category</label>
                            <select class="field-input" name="category" required>
                                <option value="Vegetables" <%= "Vegetables".equals(p.getCategory())?"selected":"" %>>Vegetables</option>
                                <option value="Fruits"     <%= "Fruits".equals(p.getCategory())    ?"selected":"" %>>Fruits</option>
                                <option value="Non-Veg"   <%= "Non-Veg".equals(p.getCategory())   ?"selected":"" %>>Non-Veg</option>
                                <option value="Milk"      <%= "Milk".equals(p.getCategory())      ?"selected":"" %>>Milk &amp; Dairy</option>
                            </select>
                        </div>
                        <div class="field-group">
                            <label class="field-label">Price (₹)</label>
                            <input class="field-input" type="number" name="price"
                                   step="0.01" min="0.01"
                                   value="<%= p.getPrice() %>" required>
                        </div>
                    </div>
<div class="field-group">
    <label class="field-label">Discount (%)</label>
    <input class="field-input" type="number" name="discount"
           value="<%= p.getDiscount() %>" min="0" max="100" step="0.1">
</div>   <div class="divider"></div>

                    <div class="field-group">
                        <label class="field-label">Quantity &amp; Unit</label>
                        <div style="display:flex; gap:10px;">
                            <input class="field-input" type="number" name="quantity"
                                   value="<%= p.getQuantity() %>" min="0"
                                   style="flex:2;" required>
                            <select class="field-input" name="unit" style="flex:1;" required>
                                <option value="kg"    <%= "kg".equals(p.getUnit())    ?"selected":"" %>>kg</option>
                                <option value="ltr"   <%= "ltr".equals(p.getUnit())   ?"selected":"" %>>ltr</option>
                                <option value="piece" <%= "piece".equals(p.getUnit()) ?"selected":"" %>>piece</option>
                                <option value="gms"   <%= "gms".equals(p.getUnit())   ?"selected":"" %>>gms</option>
                            </select>
                        </div>
                    </div>
<div class="field-group">
    <label class="field-label">GST (%)</label>
    <input class="field-input" type="number" name="gstPercent"
           value="<%= p.getGstPercent() %>"
           min="0" max="100" step="0.1" required>
</div>
                    <div class="field-group">
                        <label class="field-label">Product Image</label>
                        <div class="img-preview-wrap">
                            <img src="uploads/food/<%= p.getImagePath() %>"
                                 class="img-preview"
                                 alt="Current product image"
                                 onerror="this.style.display='none'">
                            <div class="img-info">
                                <span>Current image</span><br>
                                <%= p.getImagePath() %><br>
                                Leave empty to keep this image
                            </div>
                        </div>
                        <div class="upload-zone">
                            <input type="file" name="image" accept="image/*">
                            <div class="upload-icon">
                                <svg width="16" height="16" viewBox="0 0 16 16" fill="none">
                                    <path d="M8 11V4M8 4L5 7M8 4l3 3" stroke="#0a7e74" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
                                    <path d="M2 13h12" stroke="#0a7e74" stroke-width="1.5" stroke-linecap="round"/>
                                </svg>
                            </div>
                            <div class="upload-text"><span>Click to replace</span> image</div>
                            <div class="upload-hint">PNG, JPG up to 5MB</div>
                        </div>
                    </div>

                    <div class="btn-row">
                        <button type="submit" class="btn-submit">
                            <span class="gold-dot"></span>
                            Update Product
                        </button>
                        <a href="viewProducts.jsp" class="btn-cancel">Cancel</a>
                    </div>

                </form>
            </div>
        </div>
    </div>

</body>
</html>