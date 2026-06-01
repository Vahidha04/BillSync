<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%
    // ── Auth guard: already logged in → go to dashboard ──
    HttpSession existingSession = request.getSession(false);
    if (existingSession != null && existingSession.getAttribute("deliveryStaffId") != null) {
        response.sendRedirect(request.getContextPath() + "/delivery");
        return;
    }
    String error = (String) request.getAttribute("error");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<title>Delivery Login — BillSync</title>
<style>
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
    height: 100%;
    font-family: 'DM Sans', sans-serif;
    background: #0a0f0d;
    color: #e8ede9;
    overflow: hidden;
}

/* ── Animated background ── */
.bg { position: fixed; inset: 0; z-index: 0; overflow: hidden; }
.bg::before {
    content: '';
    position: absolute; inset: 0;
    background:
        radial-gradient(ellipse 80% 50% at 50% -10%, rgba(24,80,50,0.55) 0%, transparent 70%),
        linear-gradient(180deg, #060d09 0%, #0a1610 40%, #0d1f14 100%);
}
.stars { position: absolute; inset: 0; }
.star {
    position: absolute;
    width: 2px; height: 2px;
    background: #fff; border-radius: 50%;
    animation: twinkle var(--d, 3s) ease-in-out infinite var(--delay, 0s);
}
@keyframes twinkle {
    0%, 100% { opacity: var(--min, .2); }
    50%       { opacity: var(--max, .9); }
}
.road {
    position: absolute; bottom: 0; left: 0; right: 0;
    height: 38%; background: #111a13;
    border-top: 2px solid #1e3326;
}
.road::before {
    content: '';
    position: absolute; top: 30%; left: 0; right: 0; height: 4px;
    background: repeating-linear-gradient(90deg,#f0c040 0px,#f0c040 40px,transparent 40px,transparent 80px);
    animation: roadMove 1.2s linear infinite;
}
@keyframes roadMove { from{transform:translateX(0)} to{transform:translateX(-80px)} }
.truck-silhouette {
    position: absolute; bottom: calc(38% - 2px); left: 50%;
    transform: translateX(-50%); font-size: 2.8rem;
    filter: drop-shadow(0 4px 18px rgba(0,200,100,0.35));
    animation: truckBounce 0.4s ease-in-out infinite alternate;
}
@keyframes truckBounce {
    from { transform: translateX(-50%) translateY(0); }
    to   { transform: translateX(-50%) translateY(-3px); }
}
.beam {
    position: absolute; bottom: calc(38% + 14px); left: calc(50% + 54px);
    width: 120px; height: 20px;
    background: linear-gradient(90deg, rgba(255,240,160,0.5), transparent);
    clip-path: polygon(0 30%, 100% 0%, 100% 100%, 0 70%);
    animation: beamFlicker 0.08s linear infinite;
}
@keyframes beamFlicker { 0%,100%{opacity:.9} 50%{opacity:.75} }

/* ── Card ── */
.wrap {
    position: relative; z-index: 10;
    min-height: 100vh;
    display: flex; align-items: center; justify-content: center;
    padding: 20px;
}
.card {
    width: 100%; max-width: 360px;
    background: rgba(14,24,18,0.82);
    border: 1px solid rgba(60,110,75,0.5);
    border-radius: 20px;
    padding: 36px 28px 32px;
    backdrop-filter: blur(18px);
    box-shadow:
        0 0 0 1px rgba(0,200,100,0.06),
        0 24px 64px rgba(0,0,0,0.65),
        inset 0 1px 0 rgba(255,255,255,0.05);
    animation: cardIn .5s cubic-bezier(.22,1,.36,1) both;
}
@keyframes cardIn {
    from { opacity: 0; transform: translateY(24px) scale(.97); }
    to   { opacity: 1; transform: translateY(0) scale(1); }
}

/* ── Header ── */
.card-head { text-align: center; margin-bottom: 28px; }
.icon-ring {
    width: 64px; height: 64px; border-radius: 50%;
    background: linear-gradient(135deg,#163a22,#0e2518);
    border: 2px solid rgba(50,200,100,0.4);
    display: inline-flex; align-items: center; justify-content: center;
    font-size: 1.8rem; margin-bottom: 14px;
    box-shadow: 0 0 24px rgba(40,200,90,0.2);
    animation: pulse 2.5s ease-in-out infinite;
}
@keyframes pulse {
    0%,100% { box-shadow: 0 0 20px rgba(40,200,90,0.2); }
    50%      { box-shadow: 0 0 36px rgba(40,200,90,0.4); }
}
.card-head h1 { font-size: 1.35rem; font-weight: 700; color: #e8ede9; letter-spacing: -.01em; }
.card-head p  { font-size: .8rem; color: #5a8060; margin-top: 4px; letter-spacing: .04em; text-transform: uppercase; }

/* ── Alert ── */
.alert {
    background: rgba(200,50,50,0.12); border: 1px solid rgba(240,80,80,0.4);
    color: #ff9090; padding: 11px 14px; border-radius: 10px;
    margin-bottom: 18px; font-size: .85rem;
    display: flex; align-items: center; gap: 8px;
    animation: shake .4s ease;
}
@keyframes shake {
    0%,100%{transform:translateX(0)} 20%{transform:translateX(-6px)}
    40%{transform:translateX(6px)} 60%{transform:translateX(-4px)} 80%{transform:translateX(4px)}
}

/* ── Form ── */
.fg { margin-bottom: 16px; }
.fg label {
    display: block; font-size: .72rem; font-weight: 600;
    text-transform: uppercase; letter-spacing: .09em;
    color: #4a7055; margin-bottom: 7px;
}
.input-wrap { position: relative; display: flex; align-items: center; }
.input-icon {
    position: absolute; left: 13px; color: #3a6045;
    font-size: 1rem; pointer-events: none; transition: color .2s;
}
.fg input {
    width: 100%;
    background: rgba(255,255,255,0.04);
    border: 1.5px solid rgba(60,100,75,0.45);
    border-radius: 11px; color: #e8ede9;
    padding: 12px 14px 12px 40px;
    font-family: 'DM Sans', sans-serif; font-size: .95rem;
    transition: border-color .2s, background .2s, box-shadow .2s;
    -webkit-appearance: none;
}
.fg input::placeholder { color: #2e5038; }
.fg input:focus {
    outline: none; border-color: rgba(60,200,100,0.6);
    background: rgba(255,255,255,0.06);
    box-shadow: 0 0 0 3px rgba(50,200,100,0.1);
}
.toggle-pw {
    position: absolute; right: 13px;
    background: none; border: none; color: #3a6045;
    cursor: pointer; font-size: .9rem; padding: 4px; line-height: 1;
    transition: color .2s;
}
.toggle-pw:hover { color: #50c878; }

/* ── Submit ── */
.btn-submit {
    width: 100%; padding: 14px;
    background: linear-gradient(135deg,#1e7a40,#165c30);
    color: #d4f0de;
    border: 1px solid rgba(60,200,100,0.3);
    border-radius: 12px;
    font-family: 'DM Sans', sans-serif;
    font-size: 1rem; font-weight: 700; cursor: pointer;
    letter-spacing: .03em; transition: all .2s;
    margin-top: 6px; position: relative; overflow: hidden;
}
.btn-submit:hover {
    background: linear-gradient(135deg,#228a48,#1a6e38);
    box-shadow: 0 4px 20px rgba(30,150,70,0.4);
    transform: translateY(-1px);
}
.btn-submit:active { transform: translateY(0); }
.btn-submit.loading { pointer-events: none; color: transparent; }
.btn-submit.loading::after {
    content: ''; position: absolute; top: 50%; left: 50%;
    transform: translate(-50%,-50%);
    width: 20px; height: 20px;
    border: 2px solid rgba(212,240,222,0.3);
    border-top-color: #d4f0de; border-radius: 50%;
    animation: spin .7s linear infinite;
}
@keyframes spin { to { transform: translate(-50%,-50%) rotate(360deg); } }

/* ── Divider ── */
.divider {
    display: flex; align-items: center; gap: 10px;
    margin: 20px 0 16px;
}
.divider::before, .divider::after {
    content: ''; flex: 1; height: 1px;
    background: rgba(60,100,75,0.3);
}
.divider span { font-size: .7rem; color: #2e5038; white-space: nowrap; letter-spacing: .06em; text-transform: uppercase; }

/* ── Register link button ── */
.btn-register {
    display: flex; align-items: center; justify-content: center; gap: 8px;
    width: 100%; padding: 12px;
    background: transparent;
    border: 1.5px solid rgba(60,200,100,0.3);
    border-radius: 12px;
    color: #50c878;
    font-family: 'DM Sans', sans-serif;
    font-size: .88rem; font-weight: 600;
    text-decoration: none; cursor: pointer;
    transition: all .2s;
}
.btn-register:hover {
    background: rgba(50,200,100,0.08);
    border-color: rgba(60,200,100,0.6);
    transform: translateY(-1px);
}

/* ── Footer ── */
.card-foot {
    text-align: center; margin-top: 18px;
    font-size: .73rem; color: #2e5038;
}
.card-foot a { color: #3d7050; text-decoration: none; }
.card-foot a:hover { color: #50c878; text-decoration: underline; }
</style>
</head>
<body>

<!-- Animated background -->
<div class="bg">
    <div class="stars" id="stars"></div>
    <div class="road"></div>
    <div class="beam"></div>
    <div class="truck-silhouette">🚚</div>
</div>

<!-- Login card -->
<div class="wrap">
    <div class="card">

        <div class="card-head">
            <div class="icon-ring">🚚</div>
            <h1>Delivery Partner</h1>
            <p>BillSync · Staff Portal</p>
        </div>

        <% if (error != null) { %>
        <div class="alert">⚠ <%= error %></div>
        <% } %>

        <%-- Form POSTs to /delivery servlet with action=login --%>
        <form method="post"
              action="<%= request.getContextPath() %>/delivery"
              id="loginForm"
              onsubmit="handleSubmit(event)">

            <input type="hidden" name="action" value="login">

            <div class="fg">
                <label>Username</label>
                <div class="input-wrap">
                    <span class="input-icon">👤</span>
                    <input type="text"
                           name="username"
                           id="username"
                           placeholder="delivery_username"
                           required
                           autocomplete="username"
                           autocapitalize="none"
                           spellcheck="false">
                </div>
            </div>

            <div class="fg">
                <label>Password</label>
                <div class="input-wrap">
                    <span class="input-icon">🔒</span>
                    <input type="password"
                           name="password"
                           id="password"
                           placeholder="••••••••"
                           required
                           autocomplete="current-password">
                    <button type="button" class="toggle-pw" onclick="togglePw()" id="toggleBtn" aria-label="Show password">👁</button>
                </div>
            </div>

            <button type="submit" class="btn-submit" id="submitBtn">
                Login →
            </button>
        </form>

        <div class="divider"><span>New here?</span></div>

        <%-- Register goes directly to the JSP (no servlet needed) --%>
        <a href="<%= request.getContextPath() %>/deliveryStaffRegister.jsp" class="btn-register">
            📝 Apply as Delivery Partner
        </a>

        <%-- Back to main portal --%>
        <div class="card-foot">
            <a href="<%= request.getContextPath() %>/homepage_admin.jsp">← Back to Portal</a>
        </div>

    </div>
</div>

<script>
(function() {
    var container = document.getElementById('stars');
    var frag = document.createDocumentFragment();
    for (var i = 0; i < 90; i++) {
        var s = document.createElement('div');
        s.className = 'star';
        s.style.cssText = [
            'left:'    + Math.random() * 100 + '%',
            'top:'     + Math.random() * 62  + '%',
            '--d:'     + (2 + Math.random() * 4)  + 's',
            '--delay:' + (-Math.random() * 5)      + 's',
            '--min:'   + (.1 + Math.random() * .3),
            '--max:'   + (.6 + Math.random() * .4),
            'width:'   + (Math.random() > .85 ? 3 : 2) + 'px',
            'height:'  + (Math.random() > .85 ? 3 : 2) + 'px'
        ].join(';');
        frag.appendChild(s);
    }
    container.appendChild(frag);
})();

function togglePw() {
    var inp = document.getElementById('password');
    var btn = document.getElementById('toggleBtn');
    var show = inp.type === 'password';
    inp.type = show ? 'text' : 'password';
    btn.textContent = show ? '🙈' : '👁';
}

function handleSubmit(e) {
    var btn = document.getElementById('submitBtn');
    btn.classList.add('loading');
    // Safety: remove loading state after 6s in case of error
    setTimeout(function() { btn.classList.remove('loading'); }, 6000);
}
</script>
</body>
</html>
