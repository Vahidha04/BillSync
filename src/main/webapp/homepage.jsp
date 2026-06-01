<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%
    // If already logged in, redirect to dashboard
    HttpSession existingSession = request.getSession(false);
    if (existingSession != null) {
        String r = (String) existingSession.getAttribute("role");
        if (r != null) {
            if ("admin".equalsIgnoreCase(r)) {
                response.sendRedirect("adminDashboard.jsp"); return;
            } else if ("staff".equalsIgnoreCase(r)) {
                response.sendRedirect("staffDashboard.jsp"); return;
            } else if ("customer".equalsIgnoreCase(r)) {
                response.sendRedirect("customerDashboard.jsp"); return;
            }
        }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — home page</title>
<style>
,::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
    --bg:##0e0c0a;--surface:#141210;--card:#1c1814;
    --border:#2c2620;--amber:#d4872a;--gold:#f0c060;
    --cream:#f0e4cc;--muted:#8a7e6e;--text:#d8ccb8;
    --green:#50c878;--teal:#48b8a0;--purple:#a878d8;
}
html{scroll-behavior:smooth}
body{
    font-family:'DM Sans',sans-serif;
    background:var(--bg);color:var(--text);
    min-height:100vh;overflow-x:hidden;
}

/* Background */
.bg-canvas{
    position:fixed;inset:0;z-index:0;
    background:
        radial-gradient(ellipse 60% 50% at 90% 10%,#2a1f0e33,transparent),
        radial-gradient(ellipse 40% 40% at 10% 90%,#1a150a22,transparent),
        var(--bg);
}
.bg-grid{
    position:fixed;inset:0;z-index:0;opacity:.04;
    background-image:
        linear-gradient(var(--amber) 1px,transparent 1px),
        linear-gradient(90deg,var(--amber) 1px,transparent 1px);
    background-size:52px 52px;
}

/* ── NAVBAR ── */
.navbar{
    position:fixed;top:0;left:0;right:0;z-index:100;
    background:#0e0c0acc;backdrop-filter:blur(12px);
    border-bottom:1px solid var(--border);
    padding:.9rem 5%;
    display:flex;align-items:center;justify-content:space-between;
}
.nav-brand{
    display:flex;align-items:center;gap:.65rem;
    text-decoration:none;
}
.nav-icon{
    width:40px;height:40px;border-radius:11px;
    background:linear-gradient(135deg,var(--amber),var(--gold));
    display:flex;align-items:center;justify-content:center;
    font-size:1.1rem;box-shadow:0 0 20px #d4872a30;
}
.nav-name{
    font-family:'Playfair Display',serif;
    font-size:1.4rem;font-weight:700;color:var(--cream);
}
.nav-name span{color:var(--amber)}
.nav-links{display:flex;align-items:center;gap:.5rem}
.nav-link{
    padding:.45rem 1rem;border-radius:8px;
    font-size:.86rem;color:var(--muted);
    text-decoration:none;transition:all .2s;
}
.nav-link:hover{color:var(--cream)}
.nav-btn-login{
    padding:.45rem 1.2rem;
    border:1px solid var(--border);border-radius:8px;
    font-size:.86rem;color:var(--text);
    text-decoration:none;transition:all .2s;
}
.nav-btn-login:hover{border-color:var(--amber);color:var(--amber)}
.nav-btn-register{
    padding:.45rem 1.2rem;
    background:linear-gradient(135deg,var(--amber),var(--gold));
    border:none;border-radius:8px;
    font-size:.86rem;font-weight:600;color:#0e0c0a;
    text-decoration:none;transition:all .2s;cursor:pointer;
}
.nav-btn-register:hover{opacity:.85;transform:translateY(-1px)}

/* ── HERO ── */
.hero{
    position:relative;z-index:1;
    min-height:100vh;
    display:flex;align-items:center;justify-content:center;
    text-align:center;padding:8rem 5% 4rem;
}
.hero-inner{max-width:750px;}
.hero-badge{
    display:inline-flex;align-items:center;gap:.5rem;
    padding:.35rem 1rem;border-radius:20px;
    background:#d4872a18;border:1px solid #d4872a44;
    color:var(--amber);font-size:.78rem;font-weight:600;
    letter-spacing:.05em;margin-bottom:1.5rem;
    animation:fadeUp .6s ease both;
}
.hero-title{
    font-family:'Playfair Display',serif;
    font-size:clamp(2.2rem,5vw,3.8rem);
    font-weight:700;color:#2e7d32;
    line-height:1.15;margin-bottom:1rem;
    animation:fadeUp .6s .1s ease both;
}
.hero-title em{font-style:normal;color:var(--gold)}
.hero-sub{
    color:var(--muted);font-size:1rem;
    line-height:1.8;max-width:560px;margin:0 auto 2.5rem;
    animation:fadeUp .6s .2s ease both;
}
.hero-actions{
    display:flex;gap:1rem;justify-content:center;flex-wrap:wrap;
    animation:fadeUp .6s .3s ease both;
}
.btn-hero-primary{
    padding:.9rem 2rem;
    background:linear-gradient(135deg,var(--amber),var(--gold));
    border:none;border-radius:12px;
    font-family:'DM Sans',sans-serif;
    font-size:1rem;font-weight:700;color:#0e0c0a;
    text-decoration:none;cursor:pointer;
    box-shadow:0 4px 24px #d4872a33;
    transition:transform .2s,box-shadow .2s;
}
.btn-hero-primary:hover{
    transform:translateY(-3px);
    box-shadow:0 8px 32px #d4872a55;
}
.btn-hero-secondary{
    padding:.9rem 2rem;
    background:transparent;
    border:1px solid var(--border);
    border-radius:12px;font-size:1rem;
    color:var(--text);text-decoration:none;
    transition:all .2s;
}
.btn-hero-secondary:hover{
    border-color:var(--amber);color:var(--amber);
}

/* Stats bar */
.stats-bar{
    position:relative;z-index:1;
    display:flex;justify-content:center;flex-wrap:wrap;gap:2rem;
    padding:2rem 5%;
    border-top:1px solid var(--border);
    border-bottom:1px solid var(--border);
    background:#14121088;
    animation:fadeUp .6s .4s ease both;
}
.stat-item{text-align:center}
.stat-num{
    font-family:'Playfair Display',serif;
    font-size:2rem;font-weight:700;color:var(--gold);
}
.stat-lbl{font-size:.90rem;color:green;margin-top:.2rem}

/* ── FEATURES ── */
.section{
    position:relative;z-index:1;
    padding:5rem 5%;
}
.section-title{
    font-family:'Playfair Display',serif;
    font-size:2rem;color:#000;
    text-align:center;margin-bottom:.6rem;
}
.section-sub{
    color:var(--muted);text-align:center;
    font-size:.9rem;margin-bottom:3rem;
}
.features-grid{
    display:grid;
    grid-template-columns:repeat(auto-fit,minmax(240px,1fr));
    gap:1.2rem;max-width:1100px;margin:0 auto;
}
.feature-card{
    background:var(--card);border:1px solid var(--border);
    border-radius:16px;padding:1.8rem;
    transition:transform .2s,border-color .2s;
}
.feature-card:hover{
    transform:translateY(-4px);border-color:var(--amber);
}
.fc-icon{
    width:48px;height:48px;border-radius:12px;
    display:flex;align-items:center;justify-content:center;
    font-size:1.3rem;margin-bottom:1rem;
}
.fc-title{
    font-size:1rem;font-weight:600;
    color:var(--cream);margin-bottom:.5rem;
}
.fc-desc{font-size:.84rem;color:var(--muted);line-height:1.7}

/* ── HOW IT WORKS ── */
.how-grid{
    display:grid;
    grid-template-columns:repeat(auto-fit,minmax(200px,1fr));
    gap:1.5rem;max-width:900px;margin:0 auto;
}
.how-item{text-align:center;padding:1.5rem 1rem}
.how-num{
    width:48px;height:48px;border-radius:50%;
    background:linear-gradient(135deg,var(--amber),var(--gold));
    display:flex;align-items:center;justify-content:center;
    font-size:1.1rem;font-weight:700;color:#0e0c0a;
    margin:0 auto 1rem;
}
.how-title{
    font-size:.95rem;font-weight:600;
    color:var(--cream);margin-bottom:.4rem;
}
.how-desc{font-size:.82rem;color:var(--muted);line-height:1.6}

/* ── CTA ── */
.cta-section{
    position:relative;z-index:1;
    padding:5rem 5%;text-align:center;
}
.cta-box{
    background:linear-gradient(135deg,#1e1a13,#2a2218);
    border:1px solid var(--border);border-radius:24px;
    padding:3.5rem 2rem;max-width:700px;margin:0 auto;
    position:relative;overflow:hidden;
}
.cta-box::before{
    content:'';position:absolute;
    top:-60px;right:-60px;width:250px;height:250px;
    border-radius:50%;
    background:radial-gradient(circle,#d4872a18,transparent 70%);
}
.cta-title{
    font-family:'Playfair Display',serif;
    font-size:1.9rem;color:var(--cream);
    margin-bottom:.75rem;position:relative;z-index:1;
}
.cta-sub{
    color:var(--muted);font-size:.9rem;
    margin-bottom:2rem;position:relative;z-index:1;
}
.cta-btns{
    display:flex;gap:1rem;justify-content:center;
    flex-wrap:wrap;position:relative;z-index:1;
}

/* ── FOOTER ── */
.footer{
    position:relative;z-index:1;
    border-top:1px solid var(--border);
    padding:2rem 5%;background:#0e0c0a;              /* same black as navbar */
    border-top:1px solid #2c2620;  
    display:flex;align-items:center;
    justify-content:space-between;flex-wrap:wrap;gap:1rem;
}
.footer-brand{
    font-family:'Playfair Display',serif;
    font-size:1.1rem;color:var(--cream);
}
.footer-brand span{color:#000)}
.footer-text{font-size:.78rem;color:var(--muted)}

@keyframes fadeUp{
    from{opacity:0;transform:translateY(20px)}
    to{opacity:1;transform:translateY(0)}
}
</style>
</head>
<body>
<div class="bg-canvas"></div>
<div class="bg-grid"></div>

<!-- NAVBAR -->
<nav class="navbar">
    <a href="homepge.jsp" class="nav-brand">
        <div class="nav-icon">🧾</div>
        <div class="nav-name">Bill<span>Sync</span></div>
    </a>
    <div class="nav-links">
        <a href="#features" class="nav-link">Features</a>
        <a href="#how" class="nav-link">How It Works</a>
        <a href="login.jsp" class="nav-btn-login">Login</a>
        <a href="customerRegister.jsp" class="nav-btn-register">Register</a>
    </div>
</nav>

<!-- HERO -->
<section class="hero">
    <div class="hero-inner">
        <div class="hero-badge">🥦 Fresh Food Delivery Platform</div>
        <h1 class="hero-title">
         Fresh Food <br><em>Delivered Fast</em>
            Billing Made<br><em>Simple & Smart</em> 
        </h1>
        <p class="hero-sub">
            BillSync   is your one-stop online store for fruits, vegetables, and meat.
        Order fresh products and get fast doorstep delivery with smart billing.
        </p>
        
    </div>
</section>

<!-- STATS -->
<div class="stats-bar">
   
    <div class="stat-item">
        <div class="stat-num">100%</div>
        <div class="stat-lbl">Secure & Safe</div>
    </div>
    <div class="stat-item">
        <div class="stat-num">3</div>
        <div class="stat-lbl">User Roles</div>
    </div>
    <div class="stat-item">
        <div class="stat-num">24/7</div>
        <div class="stat-lbl">Available</div>
    </div>
</div>


<!-- FEATURES -->
<section class="section" id="features">
    <div class="section-title">Everything You Need</div>
    <div class="section-sub">Fresh food ordering made simple and convenient</div>
    <div class="features-grid">
        <div class="feature-card">
            <div class="fc-icon" style="background:#d4872a20">🥦</div>
            <div class="fc-title">Fresh Products</div>
            <div class="fc-desc">Browse and order fresh fruits, vegetables, and quality meat from trusted sources.</div>
        </div>
        <div class="feature-card">
            <div class="fc-icon" style="background:#50c87820">🛒</div>
            <div class="fc-title">Easy Ordering</div>
            <div class="fc-desc">Add items to your cart and place orders quickly with a simple checkout process.</div>
        </div>
        <div class="feature-card">
            <div class="fc-icon" style="background:#48b8a020">👤</div>
            <div class="fc-title">User Accounts</div>
            <div class="fc-desc">Register, login, and manage your profile, orders, and delivery details easily.</div>
        </div>
        <div class="feature-card">
            <div class="fc-icon" style="background:#a878d820">📦</div>
            <div class="fc-title">Order Tracking</div>
            <div class="fc-desc">Track your orders in real-time from confirmation to delivery.</div>
        </div>
        <div class="feature-card">
            <div class="fc-icon" style="background:#e8439320">🔒</div>
            <div class="fc-title">Secure Payments</div>
            <div class="fc-desc">Safe and secure payment options to ensure a smooth shopping experience.</div>
        </div>
        <div class="feature-card">
            <div class="fc-icon" style="background:#f0c06020">⚡</div>
            <div class="fc-title">Fast Delivery</div>
            <div class="fc-desc">Get your fresh food delivered quickly to your doorstep.</div>
        </div>
    </div>
</section>

<!-- HOW IT WORKS -->
<section class="section" id="how">
    <div class="section-title">How It Works</div>
    <div class="section-sub">Get started in just 3 simple steps</div>
    <div class="how-grid">
        <div class="how-item">
            <div class="how-num">1</div>
            <div class="how-title">Register</div>
            <div class="how-desc">Create your customer account with basic details in under a minute.</div>
        </div>
        <div class="how-item">
            <div class="how-num">2</div>
            <div class="how-title">Login</div>
            <div class="how-desc">Sign in securely to access your personalized dashboard.</div>
        </div>
        <div class="how-item">
            <div class="how-num">3</div>
            <div class="how-title">Manage</div>
            <div class="how-desc">View products, track your bills and manage your account easily.</div>
        </div>
    </div>
</section>



<!-- FOOTER -->
<footer class="footer"><div class="nav-icon">🧾</div>
    <div class="footer-brand">Bill<span>Sync</span></div>
    <div class="footer-text">Fresh food ordering made simple and convenient</div>
</footer>

</body>
</html>