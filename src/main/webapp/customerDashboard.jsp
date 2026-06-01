<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.CustomerDAO" %>
<%@ page import="com.sibs.model.Customer" %>
<%@ page import="com.sibs.dao.ProductDAO" %>
<%@ page import="com.sibs.dao.AddressDAO" %>
<%@ page import="com.sibs.model.CustomerAddress" %>
<%@ page import="com.sibs.model.Product" %>
<%@ page import="com.sibs.dao.BillDAO" %><%@ page import="com.sibs.servlet.WalletServlet" %>
<%@ page import="com.sibs.model.Bill" %>
<%@ page import="java.util.List" %>  <%@ page import="com.sibs.dao.DBConnection" %>
  <%@ page import="java.sql.*" %>
<%

// ── AUTH: accept EITHER attribute name your LoginServlet might set ──
Integer customerId = null;
if (session.getAttribute("customerId") != null) {
    customerId = (Integer) session.getAttribute("customerId");
} else if (session.getAttribute("userId") != null) {
    // some LoginServlet versions set userId for customers too
    Object uid = session.getAttribute("userId");
    try { customerId = Integer.parseInt(uid.toString()); } catch (Exception ignored) {}
    // If role is staff/admin this isn't a customer session
    String r = (String) session.getAttribute("role");
    if (r != null && (r.equalsIgnoreCase("admin") || r.equalsIgnoreCase("staff"))) {
        customerId = null;
    }
}

if (customerId == null) {
    response.sendRedirect("login.jsp");
    return;
}

session.setAttribute("customerId", customerId);

String fullName = session.getAttribute("fullName") != null
        ? (String) session.getAttribute("fullName") : "Customer";

ProductDAO pDao = new ProductDAO();
List<Product> products = pDao.getAllProducts();

BillDAO billDAO = new BillDAO();
List<Bill> myBills = billDAO.getBillsByCustomer(customerId);

com.sibs.dao.CartDAO cartDAO = new com.sibs.dao.CartDAO();
int cartCount = cartDAO.getCartCount(customerId);

String custCity    = session.getAttribute("city")     != null ? (String)session.getAttribute("city")     : "";
String custGender  = session.getAttribute("gender")   != null ? (String)session.getAttribute("gender")   : "";
String custUsername= session.getAttribute("username") != null ? (String)session.getAttribute("username") : "";
String custPhone   = session.getAttribute("phone")    != null ? (String)session.getAttribute("phone")    : "";
String custEmail   = session.getAttribute("email")    != null ? (String)session.getAttribute("email")    : "";
String custAddress = session.getAttribute("address")  != null ? (String)session.getAttribute("address")  : "";
String[] nameParts = fullName.split(" ", 2);
String custFirst   = nameParts.length > 0 ? nameParts[0] : fullName;
String custLast    = nameParts.length > 1 ? nameParts[1] : "";

double totalSpent = myBills.stream().mapToDouble(Bill::getTotalAmount).sum();

// ── Always reload addresses fresh ──
AddressDAO addressDAO = new AddressDAO();
List<CustomerAddress> savedAddresses = addressDAO.getAddresses(customerId);

String defaultAddrText = savedAddresses.stream()
    .filter(CustomerAddress::isDefault)
    .map(CustomerAddress::getAddressText)
    .findFirst()
    .orElse(savedAddresses.isEmpty() ? "" : savedAddresses.get(0).getAddressText());


double walletBalance = com.sibs.servlet.WalletServlet.getBalance(customerId);

/* ── Load notifications for bell badge count ── */
int unreadNotifCount = 0;
try (Connection _nc = DBConnection.getConnection();
     PreparedStatement _np = _nc.prepareStatement(
         "SELECT COUNT(*) FROM customer_notifications WHERE user_id=? AND is_read=0")) {
    _np.setInt(1, customerId);
    ResultSet _nr = _np.executeQuery();
    if (_nr.next()) unreadNotifCount = _nr.getInt(1);
} catch (Exception _ne) { /* table may not exist yet */ }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Customer Dashboard</title>


<style>
*,::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#ffffff;--card:#ffffff;--card2:#e8f5f3;
  --border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;
  --cream:#1a2e2c;--muted:#6b8f8b;--text:#1a2e2c;--text2:#3d5c58;--sw:260px;
  --green:#27a96c;--red:#e05050;--teal:#0a7e74;--purple:#7c5cbf;
  --warning:#e6a817;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* ── Sidebar ── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);border-right:1px solid var(--border);
  display:flex;flex-direction:column;position:fixed;top:0;left:0;bottom:0;z-index:100;
  box-shadow:2px 0 16px rgba(10,126,116,0.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);
  display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#ffffff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);
  border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#ffffff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-section{margin-bottom:.2rem}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;
  font-size:.87rem;font-weight:500;color:rgba(255,255,255,0.82);text-decoration:none;
  border-left:3px solid transparent;transition:all .18s;cursor:pointer;
  background:none;border-right:none;border-top:none;border-bottom:none;
  width:100%;text-align:left;font-family:'DM Sans',sans-serif}
.nav-a:hover{color:#ffffff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#ffffff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1)}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;color:#ff8a8a;
  font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;
  text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);
  padding:.9rem 1.8rem;display:flex;align-items:center;
  justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,0.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-right{display:flex;align-items:center;gap:.75rem}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);
  border-radius:20px;font-size:.74rem;color:var(--muted)}
.customer-chip{padding:.28rem .75rem;background:#fff3cd;border:1px solid var(--accent);
  border-radius:20px;font-size:.72rem;font-weight:600;color:#8a6000}
.cart-btn-head{display:none;padding:.4rem 1rem;background:var(--primary);border:none;
  border-radius:20px;color:#fff;font-weight:700;font-size:.82rem;cursor:pointer;transition:background .2s}
.cart-btn-head:hover{background:var(--primary-dk)}

/* ── Notification Bell ── */
.notif-wrap{position:relative;display:flex;align-items:center}
.notif-bell{width:38px;height:38px;border-radius:50%;background:var(--primary-lt);border:1.5px solid var(--border);
  display:flex;align-items:center;justify-content:center;cursor:pointer;font-size:1.05rem;
  transition:background .2s;position:relative}
.notif-bell:hover{background:#d4eeeb}
.notif-dot{position:absolute;top:4px;right:4px;width:9px;height:9px;border-radius:50%;
  background:var(--red);border:2px solid #fff;display:none}
.notif-dot.show{display:block}
.notif-badge{position:absolute;top:-3px;right:-3px;min-width:17px;height:17px;border-radius:9px;
  background:var(--red);color:#fff;font-size:.6rem;font-weight:800;display:none;
  align-items:center;justify-content:center;border:2px solid #fff;padding:0 3px}
.notif-badge.show{display:flex}

/* ── Notification Panel ── */
.notif-panel{position:fixed;top:0;right:-380px;width:360px;height:100vh;
  background:var(--surface);border-left:1.5px solid var(--border);
  box-shadow:-4px 0 24px rgba(10,126,116,.12);z-index:900;
  display:flex;flex-direction:column;transition:right .28s cubic-bezier(.4,0,.2,1)}
.notif-panel.open{right:0}
.notif-panel-head{padding:1.1rem 1.2rem;border-bottom:1.5px solid var(--border);
  display:flex;align-items:center;justify-content:space-between;background:var(--primary-lt)}
.notif-panel-head h3{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--text)}
.notif-panel-actions{display:flex;align-items:center;gap:.5rem}
.notif-mark-all{font-size:.75rem;color:var(--primary);background:none;border:none;cursor:pointer;
  font-family:'DM Sans',sans-serif;font-weight:600;padding:.25rem .5rem;border-radius:6px}
.notif-mark-all:hover{background:var(--primary-lt)}
.notif-close{width:28px;height:28px;border-radius:50%;background:none;border:1.5px solid var(--border);
  font-size:.85rem;cursor:pointer;display:flex;align-items:center;justify-content:center;color:var(--muted)}
.notif-close:hover{background:#fdf0ee;border-color:#e05050;color:#e05050}
.notif-list{flex:1;overflow-y:auto;padding:.6rem 0}
.notif-item{display:flex;gap:.75rem;padding:.85rem 1.1rem;border-bottom:1px solid var(--border);
  cursor:pointer;transition:background .15s;position:relative}
.notif-item:hover{background:#f9fbfb}
.notif-item.unread{background:#f0f9ff;border-left:3px solid var(--primary)}
.notif-item.unread:hover{background:#e4f4f2}
.notif-icon-wrap{width:36px;height:36px;border-radius:50%;display:flex;align-items:center;
  justify-content:center;font-size:1rem;flex-shrink:0;margin-top:.1rem}
.notif-type-REFUND       {background:#fff8e0}
.notif-type-ORDER_CANCELLED{background:#fdf0ee}
.notif-type-ORDER_UPDATE {background:#e8f5f3}
.notif-type-SUPPORT_MESSAGE{background:#eff6ff}
.notif-type-NEW_ASSIGNMENT{background:#f0fdf4}
.notif-type-default      {background:#f5f5f5}
.notif-body{flex:1;min-width:0}
.notif-title{font-size:.83rem;font-weight:700;color:var(--text);margin-bottom:.18rem;
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.notif-msg{font-size:.76rem;color:var(--muted);line-height:1.4;
  display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.notif-time{font-size:.68rem;color:var(--muted);margin-top:.25rem}
.notif-unread-dot{position:absolute;right:1rem;top:50%;transform:translateY(-50%);
  width:7px;height:7px;border-radius:50%;background:var(--primary)}
.notif-empty{text-align:center;padding:3rem 1rem;color:var(--muted)}
.notif-empty .ne-icon{font-size:2.5rem;margin-bottom:.6rem}
.notif-empty p{font-size:.85rem}
.notif-footer{padding:.75rem 1.1rem;border-top:1.5px solid var(--border);text-align:center}
.notif-footer a{font-size:.8rem;color:var(--primary);font-weight:600;text-decoration:none}
.notif-footer a:hover{text-decoration:underline}

/* overlay dimmer */
.notif-overlay{display:none;position:fixed;inset:0;background:rgba(10,30,28,.25);z-index:850}
.notif-overlay.open{display:block}
.content{padding:1.75rem;flex:1}

/* ── Tab Panes ── */
.pane{display:none}.pane.active{display:block}

/* ── Welcome ── */
.welcome{background:linear-gradient(135deg,var(--primary),var(--primary-dk));
  border:1px solid var(--border);border-radius:16px;
  padding:1.6rem 1.8rem;display:flex;align-items:center;
  justify-content:space-between;margin-bottom:1.75rem;
  position:relative;overflow:hidden}
.welcome::before{content:'';position:absolute;top:-30px;right:-30px;
  width:180px;height:180px;border-radius:50%;
  background:rgba(240,192,64,0.12)}
.wt h2{font-family:'Playfair Display',serif;font-size:1.5rem;color:#fff;margin-bottom:.25rem}
.wt h2 em{font-style:normal;color:var(--accent)}
.wt p{color:rgba(255,255,255,0.65);font-size:.84rem}
.we{font-size:3rem;position:relative;z-index:1}

/* ── Stats ── */
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(185px,1fr));
  gap:1.1rem;margin-bottom:1.75rem}
.sc{background:var(--surface);border:1px solid var(--border);
  border-radius:13px;padding:1.3rem;position:relative;overflow:hidden;
  transition:transform .2s,box-shadow .2s}
.sc:hover{transform:translateY(-3px);box-shadow:0 4px 24px rgba(10,126,116,0.12)}
.sc .al{position:absolute;top:0;left:0;right:0;height:3px;border-radius:13px 13px 0 0}
.si{font-size:1.5rem;margin-bottom:.6rem}
.sv{font-family:'Playfair Display',serif;font-size:1.9rem;font-weight:700;color:var(--text)}
.sl{font-size:.76rem;color:var(--muted);margin-top:.15rem}

/* ── Section Title ── */
.st{font-family:'Playfair Display',serif;font-size:1.1rem;
  color:var(--text);margin-bottom:.9rem;
  display:flex;align-items:center;gap:.55rem}
.st::after{content:'';flex:1;height:1px;background:var(--border)}

/* ── Quick Action Cards ── */
.action-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:1.1rem}
.ac{background:var(--surface);border:1.5px solid var(--border);
  border-radius:13px;padding:1.5rem;text-align:center;
  text-decoration:none;color:var(--text);
  transition:transform .2s,border-color .2s,background .2s;
  cursor:pointer;display:block}
.ac:hover{transform:translateY(-4px);border-color:var(--primary);background:var(--primary-lt)}
.ac .ac-icon{font-size:2rem;margin-bottom:.75rem}
.ac h3{font-size:.95rem;font-weight:600;color:var(--text);margin-bottom:.3rem}
.ac p{font-size:.78rem;color:var(--muted)}

/* ── Filter Bar ── */
.filter-bar{display:flex;align-items:center;justify-content:space-between;
  gap:20px;background:var(--primary-lt);padding:12px 16px;border-radius:10px;margin-bottom:12px;
  border:1px solid var(--border)}
.search-wrap{position:relative;flex:1;max-width:250px}
.search-wrap input{width:100%;padding:10px 16px 10px 38px;border-radius:10px;
  border:1.5px solid var(--border);outline:none;background:#fff;color:var(--text);font-size:14px}
.search-wrap input::placeholder{color:var(--muted)}
.search-wrap input:focus{border-color:var(--primary)}
.s-ico{position:absolute;left:12px;top:50%;transform:translateY(-50%);font-size:14px;color:var(--muted)}
.cat-wrap{display:flex;gap:10px;flex-wrap:wrap}
.cat-btn{padding:8px 16px;border-radius:20px;border:1.5px solid var(--border);background:#fff;
  color:var(--text2);font-size:13px;cursor:pointer;transition:0.2s;font-family:'DM Sans',sans-serif}
.cat-btn.active{background:var(--primary);color:#fff;border-color:var(--primary);font-weight:600}
.cat-btn:hover:not(.active){border-color:var(--primary);color:var(--primary)}

/* ── Shop Grid ── */
.shop-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));
  gap:15px;padding:15px;background-color:var(--bg)}
.product-card{background:#fff;border-radius:10px;border:1px solid var(--border);
  display:flex;flex-direction:column;overflow:hidden;transition:0.2s;position:relative}
.product-card:hover{box-shadow:0 4px 16px rgba(10,126,116,0.12);border-color:var(--primary)}
.img-wrap{width:100%;height:130px;background:#fff;display:flex;
  align-items:center;justify-content:center;padding:5px}
.img-wrap img{max-width:100%;max-height:100%;object-fit:contain}
.p-info{padding:8px}
.p-tag{font-size:11px;font-weight:800;text-transform:uppercase;letter-spacing:0.5px;
  color:var(--primary);margin-bottom:2px;display:block}
.p-title{font-size:15px;font-weight:700;color:var(--text);margin:0 0 4px 0}
.p-price-row{font-size:18px;font-weight:800;color:var(--primary-dk);display:flex;align-items:baseline;gap:4px}
.p-price-row span{font-size:12px;font-weight:500;color:var(--muted)}
.p-action-row{margin-top:6px;display:flex;flex-direction:column;gap:6px}
.qty-control{display:flex;align-items:center;justify-content:space-between;
  background:var(--primary-lt);border-radius:6px;height:28px;border:1px solid var(--border)}
.qty-btn{border:none;background:none;width:25px;cursor:pointer;font-size:16px;font-weight:bold;color:var(--primary)}
.qty-val{border:none;background:transparent;width:20px;text-align:center;font-size:13px;font-weight:700;color:var(--text)}
.add-cart-btn{width:100%;background:var(--accent);border:none;padding:6px;
  border-radius:6px;font-weight:700;font-size:11px;cursor:pointer;color:var(--text)}
.add-cart-btn:hover{background:var(--accent-dk);color:#fff}
.buy-btn{width:100%;background:var(--primary);border:none;padding:6px;
  border-radius:6px;font-weight:700;font-size:11px;cursor:pointer;
  color:#fff;margin-top:2px;transition:background 0.2s}
.buy-btn:hover{background:var(--primary-dk)}

/* ── Out of Stock ── */
.sold-out-overlay{
  position:absolute;top:0;left:0;right:0;bottom:0;
  background:rgba(0,0,0,0.35);display:flex;align-items:center;justify-content:center;
  z-index:2;border-radius:10px;pointer-events:none}
.sold-out-badge{
  background:var(--red);color:#fff;font-weight:800;font-size:13px;
  padding:6px 18px;border-radius:20px;letter-spacing:.06em;text-transform:uppercase}
.btn-soldout{
  width:100%;background:#e0e0e0;color:#888;border:none;padding:6px;
  border-radius:6px;font-weight:700;font-size:11px;cursor:not-allowed;margin-top:2px}
.low-stock-badge{
  font-size:10px;color:var(--warning);font-weight:700;background:#fff3cd;
  border:1px solid var(--accent);border-radius:10px;padding:2px 7px;
  display:inline-block;margin-top:3px}

#toast{position:fixed;bottom:20px;right:20px;background:#333;color:#fff;
  padding:12px 18px;border-radius:8px;font-size:14px;
  opacity:0;transform:translateY(20px);transition:all 0.4s ease;z-index:9999}
#toast.show{opacity:1;transform:translateY(0)}
.toast-success{background:var(--green)}
.toast-error{background:var(--red)}
.toast-warning{background:var(--warning)}

/* ── Stock Alert Modal ── */
.stock-modal-bg{display:none;position:fixed;inset:0;background:rgba(10,30,28,0.5);
  z-index:8000;align-items:center;justify-content:center}
.stock-modal-bg.open{display:flex}
.stock-modal{background:#fff;border-radius:16px;width:90%;max-width:380px;
  padding:2rem 1.8rem;text-align:center;box-shadow:0 24px 60px rgba(10,126,116,0.15);
  animation:addrPop .22s ease}
.stock-modal-icon{font-size:3rem;margin-bottom:.75rem}
.stock-modal h3{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text);margin-bottom:.5rem}
.stock-modal p{font-size:.88rem;color:var(--muted);margin-bottom:1.2rem;line-height:1.5}
.stock-modal-close-btn{padding:.55rem 1.6rem;background:var(--primary);color:#fff;
  border:none;border-radius:9px;font-weight:700;cursor:pointer;font-size:.88rem}
.stock-modal-close-btn:hover{background:var(--primary-dk)}

/* ── Bills Table ── */
.bills-table{width:100%;border-collapse:collapse;background:var(--surface);
  border-radius:12px;overflow:hidden;border:1px solid var(--border);
  box-shadow:0 2px 12px rgba(10,126,116,0.08)}
.bills-table th{background:var(--primary-lt);font-size:.75rem;text-transform:uppercase;
  letter-spacing:.06em;color:var(--primary);padding:.8rem 1rem;text-align:left;font-weight:700}
.bills-table td{padding:.85rem 1rem;font-size:.87rem;border-bottom:1px solid var(--border);color:var(--text2)}
.bills-table tr:last-child td{border-bottom:none}
.bills-table tr:hover td{background:var(--primary-lt)}
.badge-paid{display:inline-block;background:#d4edda;border:1px solid #b8dfc5;
  color:#155724;padding:.2rem .6rem;border-radius:10px;font-size:.72rem;font-weight:600}
.view-link{color:var(--primary);text-decoration:none;font-weight:600;font-size:.82rem}
.view-link:hover{text-decoration:underline}

/* ── Address Modal ── */
.addr-modal-bg{display:none;position:fixed;inset:0;background:rgba(10,30,28,0.5);
  z-index:9000;align-items:center;justify-content:center}
.addr-modal-bg.open{display:flex}
.addr-modal{background:#fff;border-radius:16px;width:92%;max-width:560px;
  max-height:88vh;overflow-y:auto;box-shadow:0 24px 60px rgba(10,126,116,0.15);
  animation:addrPop .2s ease;border:1px solid var(--border)}
@keyframes addrPop{from{opacity:0;transform:scale(0.95)}to{opacity:1;transform:scale(1)}}
.addr-modal-head{display:flex;align-items:center;justify-content:space-between;
  padding:1.1rem 1.4rem;border-bottom:1px solid var(--border);
  font-weight:700;font-size:.95rem;font-family:'Playfair Display',serif;color:var(--text);
  background:var(--primary-lt)}
.addr-modal-close{background:none;border:none;font-size:1.4rem;cursor:pointer;color:var(--muted)}
.addr-modal-close:hover{color:var(--red)}
.addr-modal-body{padding:1.2rem 1.4rem}
.addr-list{list-style:none;margin:0 0 1rem 0;padding:0;display:flex;flex-direction:column;gap:.65rem}
.addr-item{display:flex;align-items:flex-start;gap:.75rem;
  border:2px solid var(--border);border-radius:10px;padding:.85rem;
  cursor:pointer;transition:border-color .15s,background .15s}
.addr-item:hover{border-color:var(--accent);background:#fffdf5}
.addr-item.selected{border-color:var(--primary);background:var(--primary-lt)}
.addr-radio{width:18px;height:18px;border:2px solid var(--muted);border-radius:50%;
  margin-top:3px;flex-shrink:0;display:flex;align-items:center;justify-content:center;transition:border-color .15s}
.addr-item.selected .addr-radio{border-color:var(--primary)}
.addr-item.selected .addr-radio::after{content:'';width:10px;height:10px;background:var(--primary);border-radius:50%}
.addr-info-label{font-size:.78rem;font-weight:700;color:var(--text);text-transform:uppercase;letter-spacing:.04em;margin-bottom:.2rem}
.addr-info-text{font-size:.85rem;color:var(--text2);line-height:1.5}
.addr-default-badge{font-size:.68rem;font-weight:700;background:#d4edda;color:#155724;
  border:1px solid #b8dfc5;border-radius:10px;padding:.1rem .5rem;margin-left:.4rem;vertical-align:middle}
.addr-remove-btn{margin-left:auto;flex-shrink:0;background:none;border:1px solid #f1aeb5;
  border-radius:6px;color:var(--red);font-size:.72rem;padding:.25rem .5rem;cursor:pointer;transition:background .15s}
.addr-remove-btn:hover{background:#f8d7da}
.no-addr-msg{color:var(--muted);font-size:.85rem;padding:.5rem 0;font-style:italic}
.addr-add-section{background:var(--bg);border:1.5px dashed var(--border);border-radius:10px;padding:1rem;margin-top:.5rem}
.addr-add-title{font-size:.78rem;font-weight:700;color:var(--text);margin-bottom:.75rem;
  text-transform:uppercase;letter-spacing:.04em}
.addr-form-grid{display:grid;grid-template-columns:1fr 1fr;gap:.75rem}
.addr-field{margin-bottom:0}
.addr-field.full{grid-column:1/-1}
.addr-field label{font-size:.72rem;color:var(--muted);display:block;margin-bottom:.25rem;
  text-transform:uppercase;letter-spacing:.04em;font-weight:600}
.addr-field label .req{color:var(--red)}
.addr-field input,.addr-field select,.addr-field textarea{
  width:100%;padding:.55rem .75rem;border:1.5px solid var(--border);border-radius:7px;
  font-family:'DM Sans',sans-serif;font-size:.85rem;color:var(--text);background:#fff;outline:none}
.addr-field input:focus,.addr-field select:focus{border-color:var(--primary);box-shadow:0 0 0 2px rgba(10,126,116,0.1)}
.addr-save-btn{margin-top:.9rem;padding:.55rem 1.3rem;background:var(--primary);color:#fff;
  border:none;border-radius:7px;font-weight:700;cursor:pointer;font-size:.83rem;
  width:100%;transition:background .2s}
.addr-save-btn:hover{background:var(--primary-dk)}
.addr-modal-footer{padding:1rem 1.4rem;border-top:1px solid var(--border);display:flex;gap:.65rem;justify-content:flex-end}
.addr-btn-confirm{padding:.65rem 1.5rem;background:var(--primary);color:#fff;
  border:none;border-radius:9px;font-weight:700;font-size:.88rem;
  cursor:pointer;font-family:'DM Sans',sans-serif;transition:background .2s}
.addr-btn-confirm:hover{background:var(--primary-dk)}
.addr-btn-cancel{padding:.65rem 1.2rem;background:transparent;border:1.5px solid var(--border);
  border-radius:9px;color:var(--muted);cursor:pointer;font-family:'DM Sans',sans-serif;
  font-size:.88rem;transition:border-color .2s}
.addr-btn-cancel:hover{border-color:var(--primary);color:var(--primary)}
</style>
</head>
<body>

<!-- ── SIDEBAR ── -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= fullName.substring(0,1).toUpperCase() %></div>
    <div>
      <div class="sb-uname"><%= fullName %></div>
      <div class="sb-role">Customer</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-section">
      <div class="nav-lbl">Overview</div>
      <button class="nav-a active" onclick="switchTab('dashboard', this)">
        <span class="ni">📊</span>Dashboard
      </button>
    </div>
    <div class="nav-section">
      <div class="nav-lbl">Shopping</div>
      <button class="nav-a" onclick="switchTab('products', this)">
        <span class="ni">📦</span>View Products
      </button>
      <button class="nav-a" onclick="switchTab('bills', this)">
        <span class="ni">🧾</span>My Bills
      </button>
    </div>
     <div class="nav-section">
      <div class="nav-lbl">Orders</div>
      
      <a class="nav-a" href="<%= request.getContextPath() %>/myOrders.jsp">
        <span class="ni">📦</span>My Orders
      </a>
<a class="nav-a" href="<%= request.getContextPath() %>/walletTransactions.jsp">
    <span class="ni">💳</span>Wallet &amp; Refunds
</a>
<a class="nav-a" href="<%= request.getContextPath() %>/paymentHistory.jsp">
    <span class="ni">💳</span>Payment History
</a>
      <a class="nav-a" href="<%= request.getContextPath() %>/customerHelpdesk.jsp">
    <span class="ni">🎧</span>Help Desk
</a>
    </div>
  </nav>

  <div class="sb-foot">
    <button class="nav-a" onclick="switchTab('profile', this)">
      <span class="ni">👤</span>My Profile
    </button>
    <a class="btn-out" href="LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<!-- ── MAIN ── -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Customer Portal</div>
    <div class="tb-right">
      <button class="cart-btn-head" id="cart-btn-head" onclick="window.location.href='viewCart.jsp'">
        🛒 Cart (<span id="cartCountDisplay"><%= cartCount %></span>)
      </button>
      <!-- 🔔 NOTIFICATION BELL -->
      <div class="notif-wrap">
        <div class="notif-bell" id="notifBell" onclick="toggleNotifPanel()" title="Notifications">
          🔔
          <span class="notif-badge<%= unreadNotifCount > 0 ? " show" : "" %>" id="notifBadge">
            <%= unreadNotifCount > 0 ? (unreadNotifCount > 99 ? "99+" : String.valueOf(unreadNotifCount)) : "" %>
          </span>
        </div>
      </div>
      <div id="clk" class="tb-clock"></div>
      <div class="customer-chip">💗 CUSTOMER</div>
    </div>
  </div>

  <div class="content">

    <!-- ── PROFILE PANE ── -->
    <div id="pane-profile" class="pane">
      <div class="st">👤 My Profile</div>
      <div id="profile-view" style="background:var(--card);border:1px solid var(--border);border-radius:13px;padding:1.5rem;max-width:500px;">
        <div style="display:flex;align-items:center;gap:1rem;margin-bottom:1.5rem;">
          <div style="width:52px;height:52px;border-radius:50%;background:linear-gradient(135deg,#d4872a,#f0c040);display:flex;align-items:center;justify-content:center;font-size:1.3rem;font-weight:700;color:#0e0c0a;">
            <%= fullName.substring(0,1).toUpperCase() %>
          </div>
          <div>
            <div style="font-size:1.05rem;font-weight:700;color:var(--cream);"><%= fullName %></div>
            <div style="font-size:.75rem;color:var(--muted);">Customer Account</div>
          </div>
        </div>
        <div id="profile-details"></div>
        <button onclick="toggleEdit(true)" style="margin-top:1rem;padding:.55rem 1.4rem;background:var(--pink);border:none;border-radius:8px;color:#fff;font-weight:700;cursor:pointer;font-size:.85rem;">
          ✏️ Edit Profile
        </button>
      </div>

      <!-- ── SAVED ADDRESSES ── -->
      <div style="margin-top:1.5rem;max-width:560px;">
        <div class="st">📍 Saved Addresses</div>
        <% if (savedAddresses.isEmpty()) { %>
          <p style="color:var(--muted);font-size:.85rem;padding:.5rem 0;">No addresses saved yet.</p>
        <% } else { %>
          <div style="display:flex;flex-direction:column;gap:.7rem;">
          <% for (CustomerAddress addr : savedAddresses) { %>
            <div style="background:var(--card2);border:1px solid var(--border);border-radius:10px;padding:.9rem 1.1rem;display:flex;align-items:flex-start;gap:.75rem;">
              <div style="flex:1;">
                <div style="font-size:.78rem;font-weight:700;color:var(--cream);text-transform:uppercase;margin-bottom:.2rem;">
                  <%= addr.getLabel() %>
                  <% if (addr.isDefault()) { %>
                    <span style="font-size:.68rem;background:#0d3020;border:1px solid #1a5030;color:#50c878;padding:.1rem .5rem;border-radius:10px;margin-left:.4rem;">Default</span>
                  <% } %>
                </div>
                <div style="font-size:.85rem;color:var(--text);line-height:1.5;"><%= addr.getAddressText().replace("\n","<br>") %></div>
              </div>
              <div style="display:flex;flex-direction:column;gap:.4rem;flex-shrink:0;">
                <% if (!addr.isDefault()) { %>
                <form action="address" method="post">
                  <input type="hidden" name="action"    value="setDefault">
                  <input type="hidden" name="addressId" value="<%= addr.getId() %>">
                  <input type="hidden" name="returnTo"  value="customerDashboard.jsp?tab=profile">
                  <button style="background:var(--pink);color:#fff;border:none;border-radius:6px;padding:.3rem .7rem;font-size:.72rem;font-weight:700;cursor:pointer;">Set Default</button>
                </form>
                <% } %>
                <form action="address" method="post">
                  <input type="hidden" name="action"    value="remove">
                  <input type="hidden" name="addressId" value="<%= addr.getId() %>">
                  <input type="hidden" name="returnTo"  value="customerDashboard.jsp?tab=profile">
                  <button onclick="return confirm('Remove this address?')"
                    style="background:transparent;color:#e05050;border:1px solid #e05050;border-radius:6px;padding:.3rem .7rem;font-size:.72rem;font-weight:700;cursor:pointer;">Remove</button>
                </form>
              </div>
            </div>
          <% } %>
          </div>
        <% } %>
        <button onclick="openAddrModal(null)"
          style="margin-top:.9rem;padding:.5rem 1.1rem;background:transparent;border:1px solid var(--pink);color:var(--pink);border-radius:8px;font-size:.82rem;font-weight:700;cursor:pointer;">
          + Add New Address
        </button>
      </div>

      <!-- EDIT FORM -->
      <div id="profile-edit" style="display:none;background:#f0e4cc;border:1px solid #2a2318;border-radius:13px;padding:1.8rem;max-width:560px;margin-top:1rem;">
        <form action="UpdateProfileServlet" method="post" onsubmit="return confirmSave(event)">
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:1.2rem;margin-bottom:1.2rem;">
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">First Name *</label>
              <input type="text" name="firstName" id="edit-firstName" required style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
            </div>
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">Last Name *</label>
              <input type="text" name="lastName" id="edit-lastName" required style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
            </div>
          </div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:1.2rem;margin-bottom:1.2rem;">
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">Username *</label>
              <input type="text" name="username" id="edit-username" required style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
            </div>
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">Gender</label>
              <select name="gender" id="edit-gender" style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
                <option value="">Select</option>
                <option value="Male">Male</option>
                <option value="Female">Female</option>
                <option value="Other">Other</option>
              </select>
            </div>
          </div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:1.2rem;margin-bottom:1.2rem;">
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">Phone</label>
              <input type="text" name="phone" id="edit-phone" style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
            </div>
            <div>
              <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">Email</label>
              <input type="email" name="email" id="edit-email" style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
            </div>
          </div>
          <div style="margin-bottom:1.2rem;">
            <label style="font-size:.75rem;color:#8a7e6e;text-transform:uppercase;">City</label>
            <input type="text" name="city" id="edit-city" style="width:100%;padding:.65rem;margin-top:.4rem;background:#fff;border:1px solid #ccc;border-radius:8px;color:#333;">
          </div>
          <div style="display:flex;gap:1rem;">
            <button type="submit" style="padding:.6rem 1.6rem;background:#e84393;border:none;border-radius:8px;color:#fff;font-weight:700;cursor:pointer;">💾 Save Changes</button>
            <button type="button" onclick="toggleEdit(false)" style="padding:.6rem 1.3rem;background:#ddd;border:1px solid #bbb;border-radius:8px;color:#333;cursor:pointer;">Cancel</button>
          </div>
        </form>
      </div>
    </div>

    <!-- ── DASHBOARD PANE ── -->
    <div id="pane-dashboard" class="pane active">
      <div class="welcome">
        <div class="wt">
          <h2>Hello, <em><%= fullName %></em>! 👋</h2>
          <p>Welcome to your customer dashboard. View products and manage your bills.</p>
        </div>
        <div class="we">💗</div>
      </div>
     
 
  
 
    <div class="stats">
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--primary),#40c0b0)"></div>
          <div class="si">🧾</div>
          <div class="sv"><%= myBills.size() %></div>
          <div class="sl">My Bills</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--teal),#80d4c0)"></div>
          <div class="si">📦</div>
          <div class="sv"><%= myBills.size() %></div>
          <div class="sl">Items Ordered</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--purple),#c0a0e8)"></div>
          <div class="si">💰</div>
          <div class="sv">₹<%= String.format("%.2f", totalSpent) %></div>
          <div class="sl">Total Spent</div>
        </div>
       <div class="sc" onclick="window.location.href='walletTransactions.jsp'" style="cursor:pointer;">
          <div class="al" style="background:linear-gradient(90deg,#7c3aed,#c084fc)"></div>
          <div class="si">💳</div>
          <div class="sv" style="color:#7c3aed;">₹<%= String.format("%.2f", walletBalance) %></div>
          <div class="sl">Wallet Balance</div>
        </div>
    </div>
      <div class="st">Quick Actions</div>
      <div class="action-grid">
        <div class="ac" onclick="switchTab('products', document.querySelectorAll('.nav-a')[1])">
          <div class="ac-icon">📦</div>
          <h3>View Products</h3>
          <p>Browse available items</p>
        </div>
        <div class="ac" onclick="switchTab('bills', document.querySelectorAll('.nav-a')[2])">
          <div class="ac-icon">🧾</div>
          <h3>My Bills</h3>
          <p>View your bill history</p>
        </div>
      </div>
    </div>

    <!-- ── PRODUCTS PANE ── -->
    <div id="pane-products" class="pane">
      <div class="filter-bar">
        <div class="search-wrap">
          <span class="s-ico">🔍</span>
          <input type="text" id="prodSearch" placeholder="Search product name..." onkeyup="filterProducts()">
        </div>
        <div class="cat-wrap">
          <button class="cat-btn active" onclick="filterByCategory('All',this)">All</button>
          <button class="cat-btn" onclick="filterByCategory('Vegetables',this)">Vegetables</button>
          <button class="cat-btn" onclick="filterByCategory('Fruits',this)">Fruits</button>
          <button class="cat-btn" onclick="filterByCategory('Non-Veg',this)">Non-Veg</button>
          <button class="cat-btn" onclick="filterByCategory('Milk',this)">Milk &amp; Dairy</button>
        </div>
      </div>
      <div class="shop-grid">
        <% for(Product p : products) {
          double original   = p.getPrice();
          double discount   = p.getDiscount();
          double finalPrice = original - (original * discount / 100);
          boolean isOutOfStock = (p.getQuantity() <= 0);
          boolean isLowStock   = (!isOutOfStock && p.getQuantity() <= 5);
        %>
        <div class="product-card"
             data-category="<%= p.getCategory() %>"
             data-name="<%= p.getProductName().toLowerCase() %>">

          <% if (isOutOfStock) { %>
          <div class="sold-out-overlay">
            <span class="sold-out-badge">🚫 Sold Out</span>
          </div>
          <% } %>

          <div class="img-wrap">
            <img src="<%= request.getContextPath() %>/uploads/food/<%= p.getImagePath() %>" alt="<%= p.getProductName() %>">
          </div>
          <div class="p-info">
            <span class="p-tag"><%= p.getCategory() %></span>
            <h3 class="p-title"><%= p.getProductName() %></h3>
            <div class="p-price-row">
              ₹<%= String.format("%.2f", finalPrice) %>
              <% if(discount > 0){ %>
                <span style="text-decoration:line-through;color:#888;">₹<%= original %></span>
                <span style="color:green;">(<%= discount %>% OFF)</span>
              <% } %>
              <span>/ <%= p.getUnit() %></span>
            </div>
            <% if (isLowStock) { %>
              <div class="low-stock-badge">⚠️ Only <%= (int)p.getQuantity() %> left!</div>
            <% } %>

            <% if (!isOutOfStock) { %>
            <div class="qty-control" style="margin-top:6px;">
              <button class="qty-btn" onclick="changeQty(<%= p.getId() %>, -1)">−</button>
              <input type="text" class="qty-val" id="qty_<%= p.getId() %>" value="1" readonly>
              <button class="qty-btn" onclick="changeQty(<%= p.getId() %>, 1)">+</button>
            </div>
            <form action="CartServlet" method="post">
              <input type="hidden" name="action"      value="add">
              <input type="hidden" name="productId"   value="<%= p.getId() %>">
              <input type="hidden" name="productName" value="<%= p.getProductName() %>">
              <input type="hidden" name="price"       value="<%= finalPrice %>">
              <input type="hidden" name="imagePath"   value="<%= p.getImagePath() %>">
              <input type="hidden" name="qty"         id="cart_qty_<%= p.getId() %>" value="1">
              <button type="button" class="add-cart-btn" onclick="handleCart(<%= p.getId() %>, this.form)">🛒 Add to Cart</button>
            </form>
            <form action="billing" method="post" id="buy-form-<%= p.getId() %>">
              <input type="hidden" name="action"          value="checkout">
              <input type="hidden" name="productId"       value="<%= p.getId() %>">
              <input type="hidden" name="productName"     value="<%= p.getProductName() %>">
              <input type="hidden" name="price"           value="<%= finalPrice %>">
              <input type="hidden" name="imagePath"       value="<%= p.getImagePath() %>">
              <input type="hidden" name="qty"             id="buy_qty_<%= p.getId() %>" value="1">
              <input type="hidden" name="shippingAddress" value="">
              <button type="button" class="buy-btn"
                      onclick="handleBuy(<%= p.getId() %>, document.getElementById('buy-form-<%= p.getId() %>'))">⚡ Buy Now</button>
            </form>
            <% } else { %>
            <div style="margin-top:6px;">
              <button class="btn-soldout" onclick="showStockModal('<%= p.getProductName() %>')">🚫 Out of Stock</button>
            </div>
            <% } %>
          </div>
        </div>
        <% } %>
      </div>
    </div>

    <!-- ── BILLS PANE ── -->
    <div id="pane-bills" class="pane">
      <div class="st">🧾 My Billing History</div>
      <% if (myBills.isEmpty()) { %>
        <p style="color:var(--muted);padding:1rem 0;">You have no bills yet. Start shopping! 🛒</p>
      <% } else { %>
        <table class="bills-table">
          <thead>
            <tr>
              <th>Bill #</th><th>Date</th><th>GST</th><th>Total</th><th>Payment</th><th>Status</th><th></th>
            </tr>
          </thead>
          <tbody>
            <% for (Bill b : myBills) { %>
            <tr>
              <td>#<%= String.format("%04d", b.getBillId()) %></td>
              <td><%= b.getBillDate() != null ? new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a").format(b.getBillDate()) : "-" %></td>
              <td>₹<%= String.format("%.2f", b.getTotalTax()) %></td>
              <td>₹<%= String.format("%.2f", b.getTotalAmount()) %></td>
              <td><%= b.getPaymentMethod() %></td>
              <td><span class="badge-paid"><%= b.getPaymentStatus() %></span></td>
              <td><a class="view-link" href="billReceipt.jsp?billId=<%= b.getBillId() %>">View →</a></td>
            </tr>
            <% } %>
          </tbody>
        </table>
      <% } %>
    </div>

  </div><!-- /content -->
</div><!-- /main -->

<!-- ══ NOTIFICATION OVERLAY ══ -->
<div class="notif-overlay" id="notifOverlay" onclick="closeNotifPanel()"></div>

<!-- ══ NOTIFICATION PANEL ══ -->
<div class="notif-panel" id="notifPanel">
  <div class="notif-panel-head">
    <h3>🔔 Notifications</h3>
    <div class="notif-panel-actions">
      <button class="notif-mark-all" onclick="markAllRead()">Mark all read</button>
      <button class="notif-close" onclick="closeNotifPanel()">✕</button>
    </div>
  </div>
  <div class="notif-list" id="notifList">
    <div class="notif-empty"><div class="ne-icon">🔔</div><p>Loading…</p></div>
  </div>
  <div class="notif-footer">
    <a href="<%= request.getContextPath() %>/customerHelpdesk.jsp">View Help Desk →</a>
  </div>
</div>

<div id="toast"></div>

<!-- ══ STOCK ALERT MODAL ══ -->
<div class="stock-modal-bg" id="stockModalBg">
  <div class="stock-modal">
    <div class="stock-modal-icon">🚫</div>
    <h3>Item Unavailable</h3>
    <p id="stockModalMsg">This product is currently out of stock. Please check back later.</p>
    <button class="stock-modal-close-btn" onclick="closeStockModal()">Got it</button>
  </div>
</div>

<!-- ══ ADDRESS PICKER MODAL ══ -->
<div class="addr-modal-bg" id="addrModalBg">
  <div class="addr-modal">
    <div class="addr-modal-head">
      📍 Choose Delivery Address
      <button class="addr-modal-close" onclick="closeAddrModal()">×</button>
    </div>
    <div class="addr-modal-body">

      <% if (!savedAddresses.isEmpty()) { %>
      <ul class="addr-list" id="addrList">
        <% for (CustomerAddress addr : savedAddresses) {
             String safeText = addr.getAddressText()
                                   .replace("\\", "\\\\")
                                   .replace("'", "\\'")
                                   .replace("\n", " ")
                                   .replace("\r", "");
        %>
        <li class="addr-item <%= addr.isDefault() ? "selected" : "" %>"
            id="addr-item-<%= addr.getId() %>"
            onclick="selectAddr(<%= addr.getId() %>, '<%= safeText %>')">
          <div class="addr-radio"></div>
          <div style="flex:1">
            <div class="addr-info-label">
              <%= addr.getLabel() %>
              <% if (addr.isDefault()) { %><span class="addr-default-badge">Default</span><% } %>
            </div>
            <div class="addr-info-text"><%= addr.getAddressText().replace("\n","<br>") %></div>
          </div>
          <form action="address" method="post" style="display:inline;" onclick="event.stopPropagation()">
            <input type="hidden" name="action"    value="remove">
            <input type="hidden" name="addressId" value="<%= addr.getId() %>">
            <input type="hidden" name="returnTo"  value="customerDashboard.jsp?tab=products&openModal=1">
            <button type="submit" class="addr-remove-btn" onclick="return confirm('Remove this address?')">✕ Remove</button>
          </form>
        </li>
        <% } %>
      </ul>
      <% } else { %>
        <p class="no-addr-msg">No saved addresses yet. Add one below 👇</p>
      <% } %>

      <!-- Add Address Form -->
      <div class="addr-add-section">
        <div class="addr-add-title">➕ Add New Address</div>
        <div class="addr-form-grid">
          <div class="addr-field full">
            <label>Address Label <span class="req">*</span></label>
            <select id="newAddrLabel">
              <option value="Home">🏠 Home</option>
              <option value="Work">🏢 Work</option>
              <option value="Other">📍 Other</option>
            </select>
          </div>
          <div class="addr-field full">
            <label>Flat / House No. / Building <span class="req">*</span></label>
            <input type="text" id="addrFlat" placeholder="e.g. Flat 4B, Sunrise Apartments">
          </div>
          <div class="addr-field full">
            <label>Street / Area / Colony <span class="req">*</span></label>
            <input type="text" id="addrStreet" placeholder="e.g. MG Road, Banjara Hills">
          </div>
          <div class="addr-field full">
            <label>Landmark <span style="color:#94a3b8;">(optional)</span></label>
            <input type="text" id="addrLandmark" placeholder="e.g. Near Apollo Hospital">
          </div>
          <div class="addr-field">
            <label>City / Town <span class="req">*</span></label>
            <input type="text" id="addrCity" placeholder="e.g. Hyderabad">
          </div>
          <div class="addr-field">
            <label>State <span class="req">*</span></label>
            <input type="text" id="addrState" placeholder="e.g. Telangana">
          </div>
          <div class="addr-field">
            <label>PIN Code <span class="req">*</span></label>
            <input type="text" id="addrPin" placeholder="e.g. 500034" maxlength="6">
          </div>
          <div class="addr-field">
            <label>Phone (for delivery)</label>
            <input type="text" id="addrPhone" placeholder="e.g. 9876543210" maxlength="10">
          </div>
        </div>
        <button class="addr-save-btn" onclick="submitNewAddress()">💾 Save Address</button>
        <div id="addrSaveStatus" style="font-size:.8rem;margin-top:.5rem;display:none;"></div>
      </div>
    </div>

    <div class="addr-modal-footer">
      <button class="addr-btn-cancel" onclick="closeAddrModal()">Cancel</button>
      <button class="addr-btn-confirm" onclick="confirmAddress()">Use This Address →</button>
    </div>
  </div>
</div>

<!-- Pre-loaded default address for JS -->
<input type="hidden" id="chosenShippingAddress" value="<%= defaultAddrText.replace("\"","&quot;").replace("\n"," ") %>">

<script>
// ── GLOBALS ──────────────────────────────────────────────────────────
let selectedCategory    = "All";
let selectedAddressText = document.getElementById('chosenShippingAddress').value || "";
let pendingFormToSubmit = null;

var profileData = {
  firstName: "<%= custFirst.replace("\"","\\\"") %>",
  lastName:  "<%= custLast.replace("\"","\\\"") %>",
  username:  "<%= custUsername.replace("\"","\\\"") %>",
  gender:    "<%= custGender %>",
  phone:     "<%= custPhone %>",
  email:     "<%= custEmail.replace("\"","\\\"") %>",
  city:      "<%= custCity.replace("\"","\\\"") %>",
  address:   "<%= custAddress.replace("\"","'").replace("\n"," ").replace("\r","") %>"
};

/* ══════════════════════════════════════════════════════
   🔔  NOTIFICATION SYSTEM
══════════════════════════════════════════════════════ */
const CTX_PATH = '<%= request.getContextPath() %>';
var notifPanelOpen  = false;
var notifPollTimer  = null;
var notifLoaded     = false;

/* Icons per notification type */
var NOTIF_ICONS = {
  'REFUND':           '💸',
  'ORDER_CANCELLED':  '❌',
  'ORDER_UPDATE':     '📦',
  'SUPPORT_MESSAGE':  '💬',
  'NEW_ASSIGNMENT':   '🚚',
  'HELPDESK_REPLY':   '🎧',
  'default':          '🔔'
};

function toggleNotifPanel(){
  if(notifPanelOpen){ closeNotifPanel(); }
  else { openNotifPanel(); }
}
function openNotifPanel(){
  document.getElementById('notifPanel').classList.add('open');
  document.getElementById('notifOverlay').classList.add('open');
  notifPanelOpen = true;
  if(!notifLoaded){ fetchNotifications(); }
}
function closeNotifPanel(){
  document.getElementById('notifPanel').classList.remove('open');
  document.getElementById('notifOverlay').classList.remove('open');
  notifPanelOpen = false;
}

/* Fetch notifications from server */
function fetchNotifications(){
  fetch(CTX_PATH+'/customerNotifications?action=list')
  .then(function(r){ return r.json(); })
  .then(function(data){
    notifLoaded = true;
    renderNotifications(data.notifications || []);
    updateBadge(data.unreadCount || 0);
  })
  .catch(function(){
    document.getElementById('notifList').innerHTML=
      '<div class="notif-empty"><div class="ne-icon">⚠️</div><p>Could not load notifications.</p></div>';
  });
}

function renderNotifications(list){
  var el = document.getElementById('notifList');
  if(!list || list.length === 0){
    el.innerHTML='<div class="notif-empty"><div class="ne-icon">🎉</div><p>All caught up! No notifications yet.</p></div>';
    return;
  }
  var html = '';
  list.forEach(function(n){
    var icon   = NOTIF_ICONS[n.type] || NOTIF_ICONS['default'];
    var cls    = 'notif-type-'+(NOTIF_ICONS[n.type] ? n.type : 'default');
    var unread = !n.is_read;
    html += '<div class="notif-item'+(unread?' unread':'')+'" data-id="'+n.id+'" onclick="markOneRead('+n.id+', this)">' +
      '<div class="notif-icon-wrap '+cls+'">'+icon+'</div>' +
      '<div class="notif-body">' +
        '<div class="notif-title">'+escHtml(n.title)+'</div>' +
        '<div class="notif-msg">'+escHtml(n.message)+'</div>' +
        '<div class="notif-time">'+escHtml(n.time_ago||n.created_at||'')+'</div>' +
      '</div>' +
      (unread ? '<div class="notif-unread-dot"></div>' : '') +
    '</div>';
  });
  el.innerHTML = html;
}

function markOneRead(id, itemEl){
  if(!itemEl.classList.contains('unread')) return;
  fetch(CTX_PATH+'/customerNotifications?action=markRead&id='+id, {method:'POST'})
  .then(function(r){ return r.json(); })
  .then(function(d){
    if(d.success){
      itemEl.classList.remove('unread');
      var dot = itemEl.querySelector('.notif-unread-dot');
      if(dot) dot.remove();
      refreshBadge();
    }
  }).catch(function(){});
}

function markAllRead(){
  fetch(CTX_PATH+'/customerNotifications?action=markAllRead', {method:'POST'})
  .then(function(r){ return r.json(); })
  .then(function(d){
    if(d.success){
      document.querySelectorAll('.notif-item.unread').forEach(function(el){
        el.classList.remove('unread');
        var dot = el.querySelector('.notif-unread-dot');
        if(dot) dot.remove();
      });
      updateBadge(0);
    }
  }).catch(function(){});
}

function refreshBadge(){
  fetch(CTX_PATH+'/customerNotifications?action=count')
  .then(function(r){ return r.json(); })
  .then(function(d){ updateBadge(d.unreadCount||0); })
  .catch(function(){});
}

function updateBadge(count){
  var badge = document.getElementById('notifBadge');
  if(count > 0){
    badge.textContent = count > 99 ? '99+' : count;
    badge.classList.add('show');
    /* pulse the bell once */
    var bell = document.getElementById('notifBell');
    bell.style.animation='none';
    setTimeout(function(){ bell.style.animation=''; }, 10);
  } else {
    badge.textContent = '';
    badge.classList.remove('show');
  }
}

function escHtml(s){
  if(!s) return '';
  return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
          .replace(/"/g,'&quot;').replace(/'/g,'&#39;');
}

/* Poll every 30s for new notifications */
function startNotifPolling(){
  if(notifPollTimer) clearInterval(notifPollTimer);
  notifPollTimer = setInterval(function(){
    /* always refresh badge */
    refreshBadge();
    /* also re-render list if panel is open */
    if(notifPanelOpen) fetchNotifications();
  }, 30000);
}
startNotifPolling();
/* Do a first badge refresh after 2s (panel not open, just count) */
setTimeout(refreshBadge, 2000);
function saveAddress() {

    const data = new URLSearchParams();

    data.append("action", "add");
    data.append("label", "Home");
    data.append("flat", document.querySelector("[name='flat']").value);
    data.append("street", document.querySelector("[name='street']").value);
    data.append("landmark", document.querySelector("[name='landmark']").value);
    data.append("city", document.querySelector("[name='city']").value);
    data.append("state", document.querySelector("[name='state']").value);
    data.append("pin", document.querySelector("[name='pin']").value);

    fetch("address", {
        method: "POST",
        headers: {
            "Content-Type": "application/x-www-form-urlencoded"
        },
        body: data
    })
    .then(res => res.json())
    .then(res => {
        if (res.success) {
            alert("Address saved ✅");
            location.reload();   // IMPORTANT
        } else {
            alert(res.message || "Failed");
        }
    })
    .catch(err => {
        console.error(err);
        alert("Network error");
    });
}
// ── CLOCK ────────────────────────────────────────────────────────────
function updateClock() {
  const now = new Date();
  document.getElementById('clk').textContent =
    now.toLocaleTimeString('en-US',{hour:'2-digit',minute:'2-digit'}) +
    ' · ' + now.toLocaleDateString('en-US',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock,1000);

// ── TAB SWITCHING ─────────────────────────────────────────────────────
function switchTab(tabId, btn) {
  document.querySelectorAll('.pane').forEach(p=>p.classList.remove('active'));
  document.querySelectorAll('.nav-a').forEach(a=>a.classList.remove('active'));
  document.getElementById('pane-'+tabId).classList.add('active');
  if (btn) btn.classList.add('active');
  const cartBtn = document.getElementById('cart-btn-head');
  if (cartBtn) cartBtn.style.display = (tabId==='products') ? 'inline-block' : 'none';
  if (tabId==='products') filterProducts();
  if (tabId==='profile')  loadProfileView();
}

// ── QTY ───────────────────────────────────────────────────────────────
function changeQty(id, d) {
  let el = document.getElementById("qty_"+id);
  let v = parseInt(el.value)+d;
  if (v<1) v=1;
  el.value = v;
}

// ── ADD TO CART ───────────────────────────────────────────────────────
function handleCart(id, form) {
  document.getElementById("cart_qty_"+id).value = document.getElementById("qty_"+id).value;
  showToast("🛒 Added to cart!", "success");
  setTimeout(()=>form.submit(), 800);
}

// ── BUY NOW ─────────────────────────────────────────────────────────
function handleBuy(id, form) {
  let qtyInput  = document.getElementById("qty_"+id);
  let hiddenQty = document.getElementById("buy_qty_"+id);
  if (hiddenQty && qtyInput) hiddenQty.value = qtyInput.value;
  openAddrModal(form);
}

// ── STOCK MODAL ───────────────────────────────────────────────────────
function showStockModal(productName) {
  document.getElementById('stockModalMsg').textContent =
    '"' + productName + '" is currently out of stock. Please check back later or browse other items.';
  document.getElementById('stockModalBg').classList.add('open');
}
function closeStockModal() {
  document.getElementById('stockModalBg').classList.remove('open');
}
document.getElementById('stockModalBg').addEventListener('click', function(e){
  if (e.target===this) closeStockModal();
});

// ── FILTER ────────────────────────────────────────────────────────────
function filterByCategory(category, btn) {
  selectedCategory = category;
  document.querySelectorAll('.cat-btn').forEach(b=>b.classList.remove('active'));
  btn.classList.add('active');
  filterProducts();
}
function filterProducts() {
  const search = document.getElementById('prodSearch').value.toLowerCase();
  document.querySelectorAll('.product-card').forEach(card=>{
    const name   = card.getAttribute('data-name')||'';
    const cat    = card.getAttribute('data-category')||'';
    const matchN = name.includes(search);
    const matchC = (selectedCategory==='All'||cat===selectedCategory);
    card.style.display = (matchN && matchC) ? 'flex':'none';
  });
}

// ── TOAST ─────────────────────────────────────────────────────────────
function showToast(message, type="success") {
  let toast = document.getElementById("toast");
  toast.className="";
  toast.classList.add("show","toast-"+(type==="success"?"success":type==="warning"?"warning":"error"));
  toast.innerText=message;
  setTimeout(()=>toast.classList.remove("show"),2500);
}

// ── PROFILE ──────────────────────────────────────────────────────────
function row(label, val) {
  return '<div style="display:flex;justify-content:space-between;padding:.6rem 0;border-bottom:1px solid #2a2318;">'
       + '<span style="font-size:.8rem;color:var(--muted);">'+label+'</span>'
       + '<span style="font-size:.85rem;color:var(--cream);font-weight:600;max-width:60%;text-align:right;">'+val+'</span>'
       + '</div>';
}
function loadProfileView() {
  var d = profileData;
  document.getElementById('profile-details').innerHTML =
    row('Full Name',d.firstName+' '+d.lastName)+
    row('Username', d.username||'—')+
    row('Gender',   d.gender||'—')+
    row('Phone',    d.phone||'—')+
    row('Email',    d.email||'—')+
    row('City',     d.city||'—');
}
function toggleEdit(on) {
  document.getElementById('profile-view').style.display = on?'none':'block';
  document.getElementById('profile-edit').style.display = on?'block':'none';
  if (on) {
    document.getElementById('edit-firstName').value = profileData.firstName;
    document.getElementById('edit-lastName').value  = profileData.lastName;
    document.getElementById('edit-username').value  = profileData.username;
    document.getElementById('edit-gender').value    = profileData.gender;
    document.getElementById('edit-phone').value     = profileData.phone;
    document.getElementById('edit-email').value     = profileData.email;
    document.getElementById('edit-city').value      = profileData.city;
  }
}
function confirmSave(e) {
  var fn = document.getElementById('edit-firstName').value.trim();
  var ln = document.getElementById('edit-lastName').value.trim();
  if (!fn||!ln) { alert('Name cannot be empty.'); e.preventDefault(); return false; }
  return true;
}

// ── ADDRESS MODAL ─────────────────────────────────────────────────────
function openAddrModal(form) {
  pendingFormToSubmit = form;
  // Auto-select the already-selected item (default) if none is selected
  const alreadySelected = document.querySelector('.addr-item.selected');
  if (!alreadySelected) {
    const firstItem = document.querySelector('.addr-item');
    if (firstItem) {
      firstItem.classList.add('selected');
      const textEl = firstItem.querySelector('.addr-info-text');
      if (textEl) selectedAddressText = textEl.innerText || textEl.textContent;
    }
  }
  document.getElementById('addrModalBg').classList.add('open');
}
function closeAddrModal() {
  document.getElementById('addrModalBg').classList.remove('open');
  pendingFormToSubmit = null;
}
function selectAddr(id, text) {
  document.querySelectorAll('.addr-item').forEach(li=>li.classList.remove('selected'));
  const item = document.getElementById('addr-item-'+id);
  if (item) item.classList.add('selected');
  selectedAddressText = text;
}
//FIXED
// FIXED
function confirmAddress() {
  if (!selectedAddressText || selectedAddressText.trim()==='') {
    alert('Please select or add a delivery address first.');
    return;
  }
  const formToSubmit = pendingFormToSubmit;  // ← capture BEFORE close
  closeAddrModal();
  if (formToSubmit) {
    let hidden = formToSubmit.querySelector('input[name="shippingAddress"]');
    if (!hidden) {
      hidden = document.createElement('input');
      hidden.type = 'hidden';
      hidden.name = 'shippingAddress';
      formToSubmit.appendChild(hidden);
    }
    hidden.value = selectedAddressText;
    formToSubmit.submit();
  }
}
// ── SAVE NEW ADDRESS (AJAX) ───────────────────────────────────────────

function submitNewAddress() {
    const label    = document.getElementById('newAddrLabel').value;
    const flat     = document.getElementById('addrFlat').value.trim();
    const street   = document.getElementById('addrStreet').value.trim();
    const landmark = document.getElementById('addrLandmark').value.trim();
    const city     = document.getElementById('addrCity').value.trim();
    const state    = document.getElementById('addrState').value.trim();
    const pin      = document.getElementById('addrPin').value.trim();
    const phone    = document.getElementById('addrPhone').value.trim();

    if (!flat || !street || !city || !state || !pin) {
        showAddrStatus('❌ Please fill all required fields', 'red');
        return;
    }
    if (!/^\d{6}$/.test(pin)) {
        showAddrStatus('❌ PIN code must be 6 digits', 'red');
        return;
    }

    let addressText = flat + ', ' + street;
    if (landmark) addressText += '\nNear: ' + landmark;
    addressText += '\n' + city + ', ' + state + ' - ' + pin;
    if (phone) addressText += '\nPhone: ' + phone;

    showAddrStatus('⏳ Saving...', '#888');

    // ✅ Use URLSearchParams instead of FormData — servlets read it reliably
    const params = new URLSearchParams();
    params.append('action',      'add');
    params.append('ajax',        '1');
    params.append('label',       label);
    params.append('addressText', addressText);

    fetch('address', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: params.toString()
    })
    .then(res => {
        if (!res.ok) throw new Error('HTTP ' + res.status);
        return res.text();
    })
    .then(text => {
        console.log('Address save raw response:', text); // debug
        let data;
        try { data = JSON.parse(text); }
        catch(e) { throw new Error('Bad JSON: ' + text.substring(0, 200)); }

        if (data.success) {
            showAddrStatus('✅ Address saved! Refreshing...', 'green');
            setTimeout(() => {
                window.location.href = 'customerDashboard.jsp?tab=products&openModal=1';
            }, 700);
        } else {
            showAddrStatus('❌ ' + (data.message || 'Failed'), 'red');
        }
    })
    .catch(err => {
        console.error('Address save error:', err);
        showAddrStatus('❌ ' + err.message, 'red');
    });
}
function showAddrStatus(msg, color) {
  const el = document.getElementById('addrSaveStatus');
  if (el) { el.style.display = 'block'; el.style.color = color; el.textContent = msg; }
}
// ── PAGE INIT ─────────────────────────────────────────────────────────
window.onload = function() {
  loadProfileView();
  const urlParams = new URLSearchParams(window.location.search);
  const tab       = urlParams.get('tab');
  const msg       = urlParams.get('msg');
  const openModal = urlParams.get('openModal');

  if (tab==='products') {
    switchTab('products', document.querySelectorAll('.nav-a')[1]);
  } else if (tab==='bills') {
    switchTab('bills', document.querySelectorAll('.nav-a')[2]);
  } else if (tab==='profile') {
    switchTab('profile', null);
  }

  // Reopen address modal after page reload (address just saved)
  if (openModal==='1') {
    switchTab('products', document.querySelectorAll('.nav-a')[1]);
    setTimeout(()=> openAddrModal(null), 350);
  }

  // Toast messages
  if (msg==="saved")             showToast("✅ Profile updated successfully!");
  else if (msg==="error")        showToast("❌ Failed to save.", "error");
  else if (msg==="added")        showToast("✅ Product added to cart");
  else if (msg==="addr_added")   showToast("✅ Address saved successfully!");
  else if (msg==="sold_out")     showToast("🚫 Sorry, this item is out of stock!", "error");
  else if (msg==="insufficient") showToast("⚠️ Not enough stock available.", "warning");
  else if (msg==="cart_limit")   showToast("⚠️ Cart item limit reached.", "warning");
};
</script>
</body>
</html>