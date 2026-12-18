<%@ Page Language="C#" AutoEventWireup="true" CodeFile="landing.aspx.cs" Inherits="landing" %>

<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" lang="en">
<head runat="server">
    <meta http-equiv="Content-Type" content="text/html; charset=UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Yash Infotech Pvt. Ltd. &ndash; Web, Software &amp; Portal Solutions</title>
    <meta name="description" content="Yash Infotech Pvt. Ltd. is an IT company in Saharsa, Bihar providing website development, custom software, web portals, ERP, mobile apps and payment gateway integration." />

    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet" />
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.0/css/all.min.css" rel="stylesheet" />
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&amp;family=Poppins:wght@500;600;700;800&amp;display=swap" rel="stylesheet" />
    <link rel="shortcut icon" href="images/logo.jpeg" />

    <style>
        :root {
            --navy: #251d5e; --navy-2: #17123f; --navy-3: #3a3190;
            --red: #ed2a26; --red-2: #c71f1c; --red-soft: #fdecec;
            --ink: #1d2140; --muted: #5d6482; --bg: #f6f7fb; --line: #e4e6f0;
            --shadow: 0 10px 30px rgba(37, 29, 94, .10);
        }
        * { box-sizing: border-box; }
        html { scroll-behavior: smooth; }
        body { margin: 0; font-family: 'Inter', 'Segoe UI', sans-serif; color: var(--ink); background: #fff; line-height: 1.7; -webkit-font-smoothing: antialiased; }
        h1, h2, h3, h4, h5 { font-family: 'Poppins', 'Inter', sans-serif; color: var(--navy); margin: 0; line-height: 1.25; }
        section[id] { scroll-margin-top: 80px; }
        .wrap { max-width: 1200px; margin: 0 auto; padding: 0 22px; }
        a { text-decoration: none; }

        /* ---------- Navbar ---------- */
        .ynav { position: sticky; top: 0; z-index: 1000; background: rgba(255, 255, 255, .96); backdrop-filter: blur(8px); border-bottom: 1px solid var(--line); transition: box-shadow .2s; }
        .ynav.scrolled { box-shadow: 0 6px 22px rgba(37, 29, 94, .10); }
        .ynav-inner { display: flex; align-items: center; justify-content: space-between; gap: 18px; padding: 10px 22px; max-width: 1200px; margin: 0 auto; }
        .ynav-logo img { height: 46px; width: auto; display: block; }
        .ynav-links { display: flex; align-items: center; gap: 4px; }
        .ynav-links a.lnk { color: var(--ink); font-weight: 600; font-size: .92rem; padding: 9px 14px; border-radius: 9px; transition: color .2s, background .2s; }
        .ynav-links a.lnk:hover, .ynav-links a.lnk.active { color: var(--red); background: var(--red-soft); }
        .btn-x { display: inline-flex; align-items: center; justify-content: center; gap: 9px; padding: 12px 24px; border-radius: 11px; font-weight: 700; font-size: .93rem; border: 0; cursor: pointer; font-family: inherit; transition: transform .2s, box-shadow .2s, background .2s; }
        .btn-red { background: var(--red); color: #fff; box-shadow: 0 8px 20px rgba(237, 42, 38, .32); }
        .btn-red:hover { background: var(--red-2); transform: translateY(-2px); color: #fff; }
        .btn-navy { background: var(--navy); color: #fff; box-shadow: 0 8px 20px rgba(37, 29, 94, .28); }
        .btn-navy:hover { background: var(--navy-3); transform: translateY(-2px); color: #fff; }
        .btn-ghost { background: rgba(255, 255, 255, .08); color: #fff; border: 1px solid rgba(255, 255, 255, .35); }
        .btn-ghost:hover { background: #fff; color: var(--navy); transform: translateY(-2px); }
        .ynav .btn-x { padding: 10px 20px; margin-left: 8px; }
        .ynav-toggle { display: none; background: none; border: 1px solid var(--line); border-radius: 10px; width: 44px; height: 44px; color: var(--navy); font-size: 1.1rem; }

        /* ---------- Hero ---------- */
        .hero { position: relative; overflow: hidden; color: #fff; background: radial-gradient(900px 500px at 85% 10%, rgba(237, 42, 38, .28), transparent 60%), linear-gradient(135deg, var(--navy-2) 0%, var(--navy) 60%, #2f2680 120%); padding: 90px 0 110px; }
        .hero::before { content: ""; position: absolute; inset: 0; background-image: linear-gradient(rgba(255, 255, 255, .05) 1px, transparent 1px), linear-gradient(90deg, rgba(255, 255, 255, .05) 1px, transparent 1px); background-size: 46px 46px; mask-image: linear-gradient(to bottom, #000 30%, transparent 95%); -webkit-mask-image: linear-gradient(to bottom, #000 30%, transparent 95%); }
        .hero-grid { position: relative; display: grid; grid-template-columns: 1.05fr .95fr; gap: 50px; align-items: center; }
        .eyebrow { display: inline-flex; align-items: center; gap: 9px; padding: 7px 16px; border-radius: 50px; background: rgba(255, 255, 255, .1); border: 1px solid rgba(255, 255, 255, .22); font-size: .8rem; font-weight: 600; letter-spacing: .5px; }
        .eyebrow i { color: #ff7a76; }
        .hero h1 { color: #fff; font-size: clamp(2rem, 4.6vw, 3.3rem); font-weight: 800; margin: 20px 0 16px; }
        .hero h1 span { color: #ff6b66; }
        .hero p.lead { color: rgba(255, 255, 255, .82); font-size: 1.05rem; max-width: 560px; margin: 0 0 28px; }
        .hero-cta { display: flex; flex-wrap: wrap; gap: 14px; }
        .hero-points { display: flex; flex-wrap: wrap; gap: 10px 22px; margin-top: 30px; font-size: .88rem; color: rgba(255, 255, 255, .85); }
        .hero-points span i { color: #ff7a76; margin-right: 8px; }

        .mock { position: relative; }
        .mock-win { background: #fff; border-radius: 18px; box-shadow: 0 30px 60px rgba(0, 0, 0, .35); overflow: hidden; border: 1px solid rgba(255, 255, 255, .2); }
        .mock-bar { display: flex; gap: 7px; padding: 12px 16px; background: #eef0f8; }
        .mock-bar i { width: 11px; height: 11px; border-radius: 50%; background: #c9cde0; display: block; }
        .mock-bar i:nth-child(1) { background: #ff6b66; }
        .mock-bar i:nth-child(2) { background: #ffc857; }
        .mock-bar i:nth-child(3) { background: #5ed39a; }
        .mock-body { display: grid; grid-template-columns: 86px 1fr; min-height: 280px; }
        .mock-side { background: var(--navy); padding: 16px 12px; display: grid; gap: 10px; align-content: start; }
        .mock-side b { height: 10px; border-radius: 6px; background: rgba(255, 255, 255, .25); display: block; }
        .mock-side b:first-child { background: var(--red); }
        .mock-main { padding: 18px; display: grid; gap: 14px; align-content: start; background: #f8f9fd; }
        .mock-cards { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; }
        .mock-cards div { background: #fff; border-radius: 10px; padding: 10px; border: 1px solid var(--line); }
        .mock-cards small { display: block; height: 7px; width: 60%; background: #d9dcec; border-radius: 4px; }
        .mock-cards strong { display: block; height: 14px; width: 80%; background: var(--navy); border-radius: 5px; margin-top: 8px; }
        .mock-cards div:nth-child(2) strong { background: var(--red); }
        .mock-chart { background: #fff; border: 1px solid var(--line); border-radius: 10px; padding: 14px; display: flex; align-items: flex-end; gap: 9px; height: 120px; }
        .mock-chart i { flex: 1; border-radius: 5px 5px 0 0; background: linear-gradient(180deg, var(--navy-3), var(--navy)); display: block; }
        .mock-chart i:nth-child(3n) { background: linear-gradient(180deg, #ff6b66, var(--red)); }
        .mock-rows { display: grid; gap: 8px; }
        .mock-rows b { height: 9px; border-radius: 5px; background: #dde0ee; display: block; }
        .mock-rows b:nth-child(2) { width: 80%; } .mock-rows b:nth-child(3) { width: 60%; }
        .float-chip { position: absolute; background: #fff; border-radius: 14px; padding: 11px 16px; box-shadow: 0 16px 34px rgba(0, 0, 0, .28); display: flex; align-items: center; gap: 11px; font-size: .82rem; font-weight: 700; color: var(--navy); animation: floaty 5s ease-in-out infinite; }
        .float-chip i { width: 34px; height: 34px; border-radius: 10px; display: grid; place-items: center; background: var(--red-soft); color: var(--red); }
        .float-chip.c1 { top: -18px; left: -22px; }
        .float-chip.c2 { bottom: 28px; right: -18px; animation-delay: 1.4s; }
        .float-chip.c2 i { background: #eceaf8; color: var(--navy); }
        @keyframes floaty { 0%, 100% { transform: translateY(0); } 50% { transform: translateY(-9px); } }

        /* ---------- Sections ---------- */
        .sec { padding: 90px 0; }
        .sec.alt { background: var(--bg); }
        .sec-head { text-align: center; max-width: 700px; margin: 0 auto 52px; }
        .tag { display: inline-block; padding: 5px 15px; border-radius: 50px; background: var(--red-soft); color: var(--red); font-weight: 700; font-size: .76rem; letter-spacing: 1px; text-transform: uppercase; border: 1px solid #f7c6c4; }
        .sec-head h2 { font-size: clamp(1.6rem, 3.2vw, 2.3rem); font-weight: 800; margin: 14px 0 10px; }
        .sec-head p { color: var(--muted); margin: 0; }

        /* strip */
        .strip { background: #fff; margin-top: -54px; position: relative; z-index: 3; }
        .strip-box { background: #fff; border-radius: 18px; box-shadow: var(--shadow); border: 1px solid var(--line); display: grid; grid-template-columns: repeat(4, 1fr); }
        .strip-item { padding: 24px 22px; display: flex; gap: 14px; align-items: center; border-right: 1px solid var(--line); }
        .strip-item:last-child { border-right: 0; }
        .strip-item i { width: 46px; height: 46px; border-radius: 13px; background: var(--navy); color: #fff; display: grid; place-items: center; font-size: 1.05rem; flex-shrink: 0; }
        .strip-item:nth-child(even) i { background: var(--red); }
        .strip-item b { display: block; color: var(--navy); font-family: 'Poppins', sans-serif; font-size: .95rem; }
        .strip-item span { font-size: .8rem; color: var(--muted); }

        /* about */
        .about-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 54px; align-items: center; }
        .about-visual { position: relative; background: linear-gradient(145deg, var(--navy), var(--navy-2)); border-radius: 24px; padding: 38px; color: #fff; overflow: hidden; border-bottom: 5px solid var(--red); }
        .about-visual::after { content: ""; position: absolute; width: 260px; height: 260px; border-radius: 50%; right: -90px; top: -90px; background: rgba(237, 42, 38, .25); }
        .about-visual h3 { color: #fff; font-size: 1.35rem; margin-bottom: 18px; position: relative; z-index: 1; }
        .mv { display: grid; gap: 14px; position: relative; z-index: 1; }
        .mv div { background: rgba(255, 255, 255, .08); border: 1px solid rgba(255, 255, 255, .16); border-radius: 14px; padding: 16px 18px; }
        .mv b { display: flex; align-items: center; gap: 10px; font-family: 'Poppins', sans-serif; margin-bottom: 4px; }
        .mv b i { color: #ff7a76; }
        .mv p { margin: 0; font-size: .88rem; color: rgba(255, 255, 255, .8); }
        .about-copy h2 { font-size: clamp(1.6rem, 3vw, 2.2rem); font-weight: 800; margin: 14px 0 14px; }
        .about-copy p { color: var(--muted); margin: 0 0 14px; }
        .why { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; margin-top: 22px; }
        .why div { display: flex; gap: 12px; align-items: flex-start; }
        .why i { width: 36px; height: 36px; border-radius: 10px; background: var(--red-soft); color: var(--red); display: grid; place-items: center; flex-shrink: 0; }
        .why b { display: block; color: var(--navy); font-size: .92rem; font-family: 'Poppins', sans-serif; }
        .why span { font-size: .82rem; color: var(--muted); line-height: 1.5; display: block; }

        /* services */
        .svc-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 22px; }
        .svc { background: #fff; border: 1px solid var(--line); border-radius: 18px; padding: 28px 24px; transition: transform .25s, box-shadow .25s, border-color .25s; position: relative; overflow: hidden; }
        .svc::before { content: ""; position: absolute; left: 0; top: 0; height: 4px; width: 0; background: var(--red); transition: width .3s; }
        .svc:hover { transform: translateY(-6px); box-shadow: var(--shadow); border-color: transparent; }
        .svc:hover::before { width: 100%; }
        .svc-ico { width: 56px; height: 56px; border-radius: 16px; background: linear-gradient(135deg, var(--navy), var(--navy-3)); color: #fff; display: grid; place-items: center; font-size: 1.3rem; margin-bottom: 18px; }
        .svc:nth-child(even) .svc-ico { background: linear-gradient(135deg, var(--red), #ff5b55); }
        .svc h4 { font-size: 1.02rem; font-weight: 700; margin-bottom: 8px; }
        .svc p { font-size: .86rem; color: var(--muted); margin: 0; line-height: 1.65; }

        /* process */
        .steps { display: grid; grid-template-columns: repeat(4, 1fr); gap: 22px; counter-reset: s; position: relative; }
        .step { text-align: center; padding: 8px 14px; position: relative; }
        .step-no { width: 62px; height: 62px; border-radius: 50%; background: var(--navy); color: #fff; font-family: 'Poppins', sans-serif; font-weight: 800; font-size: 1.2rem; display: grid; place-items: center; margin: 0 auto 16px; border: 4px solid #fff; box-shadow: 0 0 0 2px var(--red); }
        .step h4 { font-size: 1rem; margin-bottom: 6px; }
        .step p { font-size: .85rem; color: var(--muted); margin: 0; }

        /* tech */
        .tech { display: flex; flex-wrap: wrap; justify-content: center; gap: 12px; }
        .tech span { background: #fff; border: 1px solid var(--line); border-radius: 50px; padding: 9px 20px; font-weight: 600; font-size: .88rem; color: var(--navy); display: inline-flex; align-items: center; gap: 9px; transition: all .2s; }
        .tech span i { color: var(--red); }
        .tech span:hover { background: var(--navy); color: #fff; border-color: var(--navy); }
        .tech span:hover i { color: #ff8884; }

        /* portal CTA */
        .portal { background: linear-gradient(135deg, var(--navy-2), var(--navy)); border-radius: 26px; padding: 50px; color: #fff; display: grid; grid-template-columns: 1.2fr .8fr; gap: 40px; align-items: center; position: relative; overflow: hidden; border-bottom: 6px solid var(--red); }
        .portal::after { content: ""; position: absolute; width: 340px; height: 340px; border-radius: 50%; background: rgba(237, 42, 38, .22); right: -110px; bottom: -150px; }
        .portal h2 { color: #fff; font-size: clamp(1.5rem, 3vw, 2.1rem); font-weight: 800; margin: 14px 0 12px; }
        .portal p { color: rgba(255, 255, 255, .82); margin: 0 0 22px; }
        .portal .tag { background: rgba(255, 255, 255, .1); color: #fff; border-color: rgba(255, 255, 255, .25); }
        .portal-list { position: relative; z-index: 1; display: grid; gap: 10px; }
        .portal-list div { display: flex; align-items: center; gap: 14px; background: rgba(255, 255, 255, .08); border: 1px solid rgba(255, 255, 255, .16); border-radius: 13px; padding: 13px 16px; font-weight: 600; font-size: .9rem; }
        .portal-list i { width: 34px; height: 34px; border-radius: 10px; background: var(--red); display: grid; place-items: center; font-size: .85rem; }
        .portal-body { position: relative; z-index: 1; }

        /* contact */
        .contact-grid { display: grid; grid-template-columns: .9fr 1.1fr; gap: 36px; align-items: start; }
        .c-cards { display: grid; gap: 16px; }
        .c-card { display: flex; gap: 16px; align-items: flex-start; background: #fff; border: 1px solid var(--line); border-left: 4px solid var(--red); border-radius: 16px; padding: 20px; box-shadow: var(--shadow); color: inherit; transition: transform .2s; }
        a.c-card:hover { transform: translateX(4px); color: inherit; }
        .c-ico { width: 48px; height: 48px; border-radius: 14px; background: var(--navy); color: #fff; display: grid; place-items: center; font-size: 1.05rem; flex-shrink: 0; }
        .c-card small { display: block; text-transform: uppercase; letter-spacing: 1px; font-size: .7rem; font-weight: 700; color: var(--muted); }
        .c-card b { display: block; color: var(--navy); font-size: 1.02rem; line-height: 1.5; }
        .form-box { background: #fff; border: 1px solid var(--line); border-radius: 22px; padding: 32px; box-shadow: var(--shadow); border-top: 5px solid var(--navy); }
        .form-box h3 { font-size: 1.3rem; margin-bottom: 4px; }
        .form-box > p { color: var(--muted); font-size: .9rem; margin: 0 0 20px; }
        .f-row { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }
        .f-input { width: 100%; padding: 13px 15px; border: 1px solid #d6d9e8; border-radius: 11px; font-family: inherit; font-size: .92rem; color: var(--ink); background: #fbfbfe; margin-bottom: 14px; transition: border-color .2s, box-shadow .2s; }
        .f-input:focus { outline: none; border-color: var(--navy); box-shadow: 0 0 0 4px rgba(37, 29, 94, .10); background: #fff; }
        textarea.f-input { resize: vertical; min-height: 110px; }
        .hp { position: absolute; left: -9999px; width: 1px; height: 1px; opacity: 0; }
        .form-msg { display: block; margin-top: 14px; padding: 12px 16px; border-radius: 11px; font-weight: 600; font-size: .88rem; }
        .form-msg:empty { display: none; }
        .form-msg.ok { background: #e8f6ee; color: #11623a; border: 1px solid #bfe3cf; }
        .form-msg.err { background: var(--red-soft); color: #9c1613; border: 1px solid #f7c6c4; }

        /* CTA band */
        .cta-band { background: var(--red); color: #fff; padding: 34px 0; }
        .cta-band .wrap { display: flex; align-items: center; justify-content: space-between; gap: 20px; flex-wrap: wrap; }
        .cta-band h3 { color: #fff; font-size: 1.35rem; }
        .cta-band p { margin: 4px 0 0; color: rgba(255, 255, 255, .9); font-size: .92rem; }
        .cta-band .btn-x { background: #fff; color: var(--red); }
        .cta-band .btn-x:hover { background: var(--navy); color: #fff; }

        /* footer */
        .yfoot { background: linear-gradient(180deg, var(--navy-2), #0d0a2a); color: rgba(255, 255, 255, .75); padding-top: 60px; }
        .yfoot-grid { display: grid; grid-template-columns: 1.4fr 1fr 1fr 1.3fr; gap: 38px; }
        .yfoot-logo { display: inline-block; background: #fff; padding: 8px 14px; border-radius: 12px; margin-bottom: 16px; }
        .yfoot-logo img { height: 42px; width: auto; display: block; }
        .yfoot p { font-size: .88rem; line-height: 1.75; margin: 0 0 14px; }
        .yfoot h5 { color: #fff; font-size: .98rem; margin-bottom: 18px; padding-bottom: 10px; position: relative; }
        .yfoot h5::after { content: ""; position: absolute; left: 0; bottom: 0; width: 34px; height: 3px; border-radius: 3px; background: var(--red); }
        .yfoot ul { list-style: none; padding: 0; margin: 0; display: grid; gap: 10px; }
        .yfoot ul a { color: rgba(255, 255, 255, .75); font-size: .88rem; display: inline-flex; gap: 9px; align-items: center; transition: color .2s, transform .2s; }
        .yfoot ul a i { color: #ff6b66; font-size: .65rem; }
        .yfoot ul a:hover { color: #fff; transform: translateX(3px); }
        .yf-contact li { display: flex; gap: 12px; align-items: flex-start; font-size: .88rem; line-height: 1.6; }
        .yf-contact li > i { width: 34px; height: 34px; border-radius: 10px; background: rgba(237, 42, 38, .2); color: #ff7a76; display: grid; place-items: center; flex-shrink: 0; font-size: .85rem; }
        .yf-contact a { color: #fff; font-weight: 600; }
        .yf-contact a:hover { color: #ff7a76; }
        .yf-contact small { display: block; color: rgba(255, 255, 255, .5); font-size: .7rem; letter-spacing: .7px; text-transform: uppercase; }
        .social { display: flex; gap: 10px; }
        .social a { width: 38px; height: 38px; border-radius: 11px; background: rgba(255, 255, 255, .08); color: #fff; display: grid; place-items: center; transition: background .2s, transform .2s; }
        .social a:hover { background: var(--red); transform: translateY(-3px); }
        .yfoot-bottom { margin-top: 44px; padding: 20px 0; border-top: 1px solid rgba(255, 255, 255, .12); display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 10px 24px; font-size: .84rem; }
        .fpl { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 16px; }
        .fpl a { color: rgba(255, 255, 255, .85); font-weight: 600; font-size: .84rem; padding: 3px 0; border-bottom: 1px solid transparent; transition: color .2s, border-color .2s; }
        .fpl a i { color: #ff6b66; margin-right: 6px; font-size: .78rem; }
        .fpl a:hover { color: #fff; border-bottom-color: #ff6b66; }
        .fp-dot { width: 4px; height: 4px; border-radius: 50%; background: #ff6b66; }

        /* reveal */
        .rv { opacity: 0; transform: translateY(22px); transition: opacity .7s ease, transform .7s ease; }
        .rv.in { opacity: 1; transform: none; }
        @media (prefers-reduced-motion: reduce) { .rv { opacity: 1; transform: none; transition: none; } .float-chip { animation: none; } html { scroll-behavior: auto; } }

        /* responsive */
        @media (max-width: 1100px) { .svc-grid { grid-template-columns: repeat(2, 1fr); } .yfoot-grid { grid-template-columns: 1fr 1fr; } }
        @media (max-width: 991px) {
            .hero-grid, .about-grid, .portal, .contact-grid { grid-template-columns: 1fr; }
            .hero { padding: 64px 0 100px; }
            .mock { max-width: 520px; margin: 10px auto 0; }
            .strip-box { grid-template-columns: 1fr 1fr; }
            .strip-item:nth-child(2) { border-right: 0; }
            .strip-item:nth-child(-n+2) { border-bottom: 1px solid var(--line); }
            .steps { grid-template-columns: 1fr 1fr; row-gap: 34px; }
            .ynav-toggle { display: block; }
            .ynav-links { display: none; position: absolute; left: 0; right: 0; top: 100%; background: #fff; flex-direction: column; align-items: stretch; padding: 12px 18px 18px; border-bottom: 1px solid var(--line); box-shadow: 0 16px 24px rgba(37, 29, 94, .12); }
            .ynav-links.open { display: flex; }
            .ynav-links .btn-x { margin: 8px 0 0; }
        }
        @media (max-width: 640px) {
            .sec { padding: 64px 0; }
            .svc-grid, .why, .f-row, .strip-box, .steps, .yfoot-grid { grid-template-columns: 1fr; }
            .strip-item { border-right: 0; border-bottom: 1px solid var(--line); }
            .strip-item:last-child { border-bottom: 0; }
            .portal { padding: 32px 22px; }
            .form-box { padding: 24px 18px; }
            .float-chip.c1 { left: 6px; } .float-chip.c2 { right: 6px; }
            .yfoot-bottom { flex-direction: column; text-align: center; }
            .fpl { justify-content: center; } .fpl .fp-dot { display: none; } .fpl a { margin: 0 8px; }
        }
    </style>
</head>
<body>
    <form id="form1" runat="server">

        <!-- ================= NAVBAR ================= -->
        <header class="ynav" id="ynav">
            <div class="ynav-inner">
                <a href="landing.aspx" class="ynav-logo" aria-label="Yash Infotech Pvt. Ltd.">
                    <img src="images/logo.jpeg" alt="Yash Infotech Private Limited" />
                </a>
                <button type="button" class="ynav-toggle" id="navToggle" aria-label="Menu"><i class="fa fa-bars"></i></button>
                <nav class="ynav-links" id="navLinks">
                    <a href="#home" class="lnk active">Home</a>
                    <a href="#about" class="lnk">About Us</a>
                    <a href="#services" class="lnk">Services</a>
                    <a href="#portal" class="lnk">Student Portal</a>
                    <a href="#contact" class="lnk">Contact Us</a>
                    <a href="Index.aspx" class="btn-x btn-red"><i class="fa fa-graduation-cap"></i> Student Services</a>
                </nav>
            </div>
        </header>

        <!-- ================= HERO ================= -->
        <section class="hero" id="home">
            <div class="wrap hero-grid">
                <div class="rv">
                    <span class="eyebrow"><i class="fa fa-bolt"></i> IT Services &amp; Software Company</span>
                    <h1>Smart <span>Web &amp; Software</span> Solutions for Growing Institutions &amp; Businesses</h1>
                    <p class="lead">Yash Infotech Pvt. Ltd. designs, builds and supports websites, custom software and online portals &ndash; secure, scalable and made around the way you work.</p>
                    <div class="hero-cta">
                        <a href="#contact" class="btn-x btn-red"><i class="fa fa-paper-plane"></i> Get a Free Consultation</a>
                        <a href="Index.aspx" class="btn-x btn-ghost"><i class="fa fa-graduation-cap"></i> Student Services Portal</a>
                    </div>
                    <div class="hero-points">
                        <span><i class="fa fa-circle-check"></i>Custom-built solutions</span>
                        <span><i class="fa fa-circle-check"></i>Secure &amp; scalable</span>
                        <span><i class="fa fa-circle-check"></i>Dedicated support</span>
                    </div>
                </div>

                <div class="mock rv">
                    <div class="mock-win">
                        <div class="mock-bar"><i></i><i></i><i></i></div>
                        <div class="mock-body">
                            <div class="mock-side"><b></b><b></b><b></b><b></b><b></b></div>
                            <div class="mock-main">
                                <div class="mock-cards"><div><small></small><strong></strong></div><div><small></small><strong></strong></div><div><small></small><strong></strong></div></div>
                                <div class="mock-chart"><i style="height:40%"></i><i style="height:62%"></i><i style="height:48%"></i><i style="height:80%"></i><i style="height:56%"></i><i style="height:92%"></i><i style="height:68%"></i></div>
                                <div class="mock-rows"><b></b><b></b><b></b></div>
                            </div>
                        </div>
                    </div>
                    <div class="float-chip c1"><i class="fa fa-code"></i> Clean Code</div>
                    <div class="float-chip c2"><i class="fa fa-shield-halved"></i> Secure Payments</div>
                </div>
            </div>
        </section>

        <div class="strip">
            <div class="wrap">
                <div class="strip-box rv">
                    <div class="strip-item"><i class="fa fa-globe"></i><div><b>Web Solutions</b><span>Websites &amp; web apps</span></div></div>
                    <div class="strip-item"><i class="fa fa-laptop-code"></i><div><b>Software Solutions</b><span>Custom &amp; ERP systems</span></div></div>
                    <div class="strip-item"><i class="fa fa-credit-card"></i><div><b>Payment Integration</b><span>Gateways &amp; APIs</span></div></div>
                    <div class="strip-item"><i class="fa fa-headset"></i><div><b>Support</b><span>Maintenance &amp; help</span></div></div>
                </div>
            </div>
        </div>

        <!-- ================= ABOUT ================= -->
        <section class="sec" id="about">
            <div class="wrap">
                <div class="about-grid">
                    <div class="about-visual rv">
                        <h3>What drives us</h3>
                        <div class="mv">
                            <div><b><i class="fa fa-bullseye"></i> Our Mission</b><p>To make technology simple, reliable and affordable, so every institution and business can work smarter online.</p></div>
                            <div><b><i class="fa fa-eye"></i> Our Vision</b><p>To be a trusted technology partner known for dependable software, honest communication and lasting support.</p></div>
                            <div><b><i class="fa fa-handshake"></i> Our Promise</b><p>Clear timelines, clean work and a team that stays with you after the launch.</p></div>
                        </div>
                    </div>

                    <div class="about-copy rv">
                        <span class="tag">About Us</span>
                        <h2>A technology partner you can rely on</h2>
                        <p><b>Yash Infotech Private Limited</b> is an IT company based in Saharsa, Bihar. We provide web solutions, software solutions and online portals for educational institutions, businesses and organisations.</p>
                        <p>From a simple website to a full management system with online payments, we handle everything &ndash; planning, design, development, deployment and long-term support &ndash; so that you can focus on your work while we take care of the technology.</p>
                        <div class="why">
                            <div><i class="fa fa-pen-ruler"></i><span><b>Tailor-made</b>Built around your process, not a generic template.</span></div>
                            <div><i class="fa fa-lock"></i><span><b>Secure &amp; Reliable</b>Safe handling of data and online payments.</span></div>
                            <div><i class="fa fa-clock"></i><span><b>On-time Delivery</b>Transparent milestones and regular updates.</span></div>
                            <div><i class="fa fa-user-gear"></i><span><b>Dedicated Support</b>Quick help whenever you need us.</span></div>
                        </div>
                    </div>
                </div>
            </div>
        </section>

        <!-- ================= SERVICES ================= -->
        <section class="sec alt" id="services">
            <div class="wrap">
                <div class="sec-head rv">
                    <span class="tag">Our Services</span>
                    <h2>Everything you need to go digital</h2>
                    <p>End-to-end IT services &ndash; from idea to launch and beyond.</p>
                </div>
                <div class="svc-grid">
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-globe"></i></div><h4>Website Design &amp; Development</h4><p>Fast, responsive and SEO-friendly websites that present your organisation professionally.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-laptop-code"></i></div><h4>Custom Software Development</h4><p>Software built exactly for your workflow &ndash; desktop, web or cloud based.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-building-columns"></i></div><h4>Web Portals &amp; ERP</h4><p>College, school and business management portals for admissions, fees, records and reports.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-mobile-screen-button"></i></div><h4>Mobile App Development</h4><p>User-friendly mobile applications that keep your customers and students connected.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-credit-card"></i></div><h4>Payment Gateway &amp; API Integration</h4><p>Secure online payment collection and smooth integration with third-party services.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-palette"></i></div><h4>UI / UX Design</h4><p>Clean, modern and easy-to-use interfaces designed for a great user experience.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-server"></i></div><h4>Hosting, Domain &amp; Maintenance</h4><p>Reliable hosting, regular updates, backups and monitoring for peace of mind.</p></div>
                    <div class="svc rv"><div class="svc-ico"><i class="fa fa-lightbulb"></i></div><h4>IT Consulting &amp; Support</h4><p>Practical technology advice and quick support to keep your systems running smoothly.</p></div>
                </div>
            </div>
        </section>

        <!-- ================= PROCESS ================= -->
        <section class="sec" id="process">
            <div class="wrap">
                <div class="sec-head rv">
                    <span class="tag">How We Work</span>
                    <h2>A simple, transparent process</h2>
                    <p>You always know what is happening and what comes next.</p>
                </div>
                <div class="steps">
                    <div class="step rv"><div class="step-no">1</div><h4>Discover</h4><p>We understand your needs, users and goals.</p></div>
                    <div class="step rv"><div class="step-no">2</div><h4>Design</h4><p>We plan the features and design a clear interface.</p></div>
                    <div class="step rv"><div class="step-no">3</div><h4>Develop</h4><p>We build, test and refine with your feedback.</p></div>
                    <div class="step rv"><div class="step-no">4</div><h4>Deploy &amp; Support</h4><p>We launch and keep supporting you afterwards.</p></div>
                </div>
                <div class="tech rv" style="margin-top:50px">
                    <span><i class="fa-brands fa-microsoft"></i> ASP.NET / .NET Core</span>
                    <span><i class="fa fa-code"></i> C#</span>
                    <span><i class="fa-brands fa-angular"></i> Angular</span>
                    <span><i class="fa-brands fa-react"></i> React</span>
                    <span><i class="fa fa-database"></i> SQL Server</span>
                    <span><i class="fa fa-plug"></i> REST APIs</span>
                    <span><i class="fa-brands fa-html5"></i> HTML5 / CSS3 / JS</span>
                </div>
            </div>
        </section>

        <!-- ================= STUDENT PORTAL ================= -->
        <section class="sec alt" id="portal">
            <div class="wrap">
                <div class="portal rv">
                    <div class="portal-body">
                        <span class="tag">Student Services Portal</span>
                        <h2>Need a certificate, migration or admit card?</h2>
                        <p>Students can use our online services portal to apply for certificates, migration, admit cards, duplicate documents and to pay fees &ndash; all from one place. Choose the service you need and get started.</p>
                        <a href="Index.aspx" class="btn-x btn-red"><i class="fa fa-arrow-right"></i> Go to Student Portal</a>
                    </div>
                    <div class="portal-list">
                        <div><i class="fa fa-certificate"></i> Certificate &amp; Duplicate Certificate</div>
                        <div><i class="fa fa-right-from-bracket"></i> Migration Certificate</div>
                        <div><i class="fa fa-id-card"></i> Admit Card &amp; Registration</div>
                        <div><i class="fa fa-credit-card"></i> Fee Payment &amp; Verification</div>
                    </div>
                </div>
            </div>
        </section>

        <!-- ================= CONTACT ================= -->
        <section class="sec" id="contact">
            <div class="wrap">
                <div class="sec-head rv">
                    <span class="tag">Contact Us</span>
                    <h2>Let&#39;s talk about your project</h2>
                    <p>Call, write or send us an enquiry &ndash; we will get back to you soon.</p>
                </div>
                <div class="contact-grid">
                    <div class="c-cards rv">
                        <a href="tel:+919717273705" class="c-card">
                            <div class="c-ico"><i class="fa fa-phone"></i></div>
                            <div><small>Phone</small><b>+91-9717273705</b></div>
                        </a>
                        <a href="mailto:info@yashinfo.co.in" class="c-card">
                            <div class="c-ico"><i class="fa fa-envelope"></i></div>
                            <div><small>Email</small><b>info@yashinfo.co.in</b></div>
                        </a>
                        <div class="c-card">
                            <div class="c-ico"><i class="fa fa-location-dot"></i></div>
                            <div><small>Address</small><b>Maheshwar Complex, Tiwari Tola,<br />Bypass Road, Ward No. 20,<br />Saharsa, Bihar - 852201</b></div>
                        </div>
                        <a href="https://www.google.com/maps/search/?api=1&amp;query=Maheshwar+Complex+Tiwari+Tola+Bypass+Road+Saharsa+Bihar+852201" target="_blank" rel="noopener noreferrer" class="btn-x btn-navy"><i class="fa fa-diamond-turn-right"></i> Get Directions</a>
                    </div>

                    <div class="form-box rv">
                        <h3>Send us an enquiry</h3>
                        <p>Tell us a little about what you need.</p>
                        <div class="f-row">
                            <asp:TextBox ID="txtName" runat="server" CssClass="f-input" placeholder="Your Name *" MaxLength="80"></asp:TextBox>
                            <asp:TextBox ID="txtPhone" runat="server" CssClass="f-input" placeholder="Phone Number *" MaxLength="20"></asp:TextBox>
                        </div>
                        <div class="f-row">
                            <asp:TextBox ID="txtEmail" runat="server" CssClass="f-input" placeholder="Email Address" MaxLength="120"></asp:TextBox>
                            <asp:DropDownList ID="ddlService" runat="server" CssClass="f-input">
                                <asp:ListItem Text="Service you need" Value="General enquiry"></asp:ListItem>
                                <asp:ListItem Text="Website Design &amp; Development" Value="Website Design and Development"></asp:ListItem>
                                <asp:ListItem Text="Custom Software Development" Value="Custom Software Development"></asp:ListItem>
                                <asp:ListItem Text="Web Portal / ERP" Value="Web Portal / ERP"></asp:ListItem>
                                <asp:ListItem Text="Mobile App Development" Value="Mobile App Development"></asp:ListItem>
                                <asp:ListItem Text="Payment Gateway / API Integration" Value="Payment Gateway / API Integration"></asp:ListItem>
                                <asp:ListItem Text="UI / UX Design" Value="UI / UX Design"></asp:ListItem>
                                <asp:ListItem Text="Hosting &amp; Maintenance" Value="Hosting and Maintenance"></asp:ListItem>
                                <asp:ListItem Text="Other" Value="Other"></asp:ListItem>
                            </asp:DropDownList>
                        </div>
                        <asp:TextBox ID="txtMessage" runat="server" CssClass="f-input" TextMode="MultiLine" Rows="4" placeholder="Your Message *"></asp:TextBox>
                        <asp:TextBox ID="txtHp" runat="server" CssClass="hp" TabIndex="-1" autocomplete="off"></asp:TextBox>
                        <asp:Button ID="btnSend" runat="server" Text="Send Enquiry" CssClass="btn-x btn-red" OnClick="btnSend_Click" />
                        <asp:Label ID="lblMsg" runat="server" CssClass="form-msg"></asp:Label>
                    </div>
                </div>
            </div>
        </section>

        <!-- ================= CTA BAND ================= -->
        <section class="cta-band">
            <div class="wrap">
                <div>
                    <h3>Have a project in mind?</h3>
                    <p>Call us today for a free consultation and a no-obligation quote.</p>
                </div>
                <a href="tel:+919717273705" class="btn-x"><i class="fa fa-phone"></i> +91-9717273705</a>
            </div>
        </section>

        <!-- ================= FOOTER ================= -->
        <footer class="yfoot">
            <div class="wrap">
                <div class="yfoot-grid">
                    <div>
                        <a href="landing.aspx" class="yfoot-logo"><img src="images/logo.jpeg" alt="Yash Infotech Private Limited" /></a>
                        <p>Yash Infotech Pvt. Ltd. is an IT company providing web solutions, software solutions and online portals for institutions and businesses &ndash; built with care and supported for the long run.</p>
                        <div class="social">
                            <a href="mailto:info@yashinfo.co.in" aria-label="Email"><i class="fa fa-envelope"></i></a>
                            <a href="tel:+919717273705" aria-label="Call"><i class="fa fa-phone"></i></a>
                            <a href="https://wa.me/919717273705" target="_blank" rel="noopener noreferrer" aria-label="WhatsApp"><i class="fa-brands fa-whatsapp"></i></a>
                        </div>
                    </div>

                    <div>
                        <h5>Our Services</h5>
                        <ul>
                            <li><a href="#services"><i class="fa fa-chevron-right"></i> Website Development</a></li>
                            <li><a href="#services"><i class="fa fa-chevron-right"></i> Custom Software</a></li>
                            <li><a href="#services"><i class="fa fa-chevron-right"></i> Web Portals &amp; ERP</a></li>
                            <li><a href="#services"><i class="fa fa-chevron-right"></i> Mobile Apps</a></li>
                            <li><a href="#services"><i class="fa fa-chevron-right"></i> Payment Integration</a></li>
                        </ul>
                    </div>

                    <div>
                        <h5>Quick Links</h5>
                        <ul>
                            <li><a href="#home"><i class="fa fa-chevron-right"></i> Home</a></li>
                            <li><a href="#about"><i class="fa fa-chevron-right"></i> About Us</a></li>
                            <li><a href="#contact"><i class="fa fa-chevron-right"></i> Contact Us</a></li>
                            <li><a href="Index.aspx"><i class="fa fa-chevron-right"></i> Student Services Portal</a></li>
                            <li><a href="term_conditions.aspx"><i class="fa fa-chevron-right"></i> Portal Terms &amp; Policies</a></li>
                        </ul>
                    </div>

                    <div>
                        <h5>Get in Touch</h5>
                        <ul class="yf-contact">
                            <li><i class="fa fa-location-dot"></i><span><small>Address</small>Maheshwar Complex, Tiwari Tola,<br />Bypass Road, Ward No. 20,<br />Saharsa, Bihar - 852201</span></li>
                            <li><i class="fa fa-phone"></i><span><small>Phone</small><a href="tel:+919717273705">+91-9717273705</a></span></li>
                            <li><i class="fa fa-envelope"></i><span><small>Email</small><a href="mailto:info@yashinfo.co.in">info@yashinfo.co.in</a></span></li>
                        </ul>
                    </div>
                </div>

                <div class="yfoot-bottom">
                    <span>&#169; <asp:Literal ID="litYear" runat="server" Text="2026"></asp:Literal> Yash Infotech Pvt. Ltd. All Rights Reserved.</span>
                    <nav class="fpl" aria-label="Policies">
                        <a href="term_conditions.aspx"><i class="fa fa-file-contract"></i> Terms &amp; Conditions</a>
                        <span class="fp-dot"></span>
                        <a href="term_conditions.aspx?tab=privacy"><i class="fa fa-shield-halved"></i> Privacy Policy</a>
                        <span class="fp-dot"></span>
                        <a href="term_conditions.aspx?tab=refund"><i class="fa fa-rotate-left"></i> Refund &amp; Cancellation</a>
                    </nav>
                </div>
            </div>
        </footer>

        <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
        <script type="text/javascript">
            /* Mobile menu */
            var navLinks = document.getElementById('navLinks');
            document.getElementById('navToggle').addEventListener('click', function () { navLinks.classList.toggle('open'); });
            navLinks.querySelectorAll('a').forEach(function (a) {
                a.addEventListener('click', function () { navLinks.classList.remove('open'); });
            });

            /* Navbar shadow + active link */
            var nav = document.getElementById('ynav');
            var spyLinks = navLinks.querySelectorAll('a.lnk');
            var spyIds = ['home', 'about', 'services', 'portal', 'contact'];
            function onScroll() {
                nav.classList.toggle('scrolled', window.scrollY > 10);
                var current = 'home';
                spyIds.forEach(function (id) {
                    var el = document.getElementById(id);
                    if (el && el.getBoundingClientRect().top <= 120) current = id;
                });
                spyLinks.forEach(function (l) { l.classList.toggle('active', l.getAttribute('href') === '#' + current); });
            }
            window.addEventListener('scroll', onScroll, { passive: true });
            onScroll();

            /* Reveal on scroll */
            var rv = document.querySelectorAll('.rv');
            if ('IntersectionObserver' in window) {
                var io = new IntersectionObserver(function (entries) {
                    entries.forEach(function (en) {
                        if (en.isIntersecting) { en.target.classList.add('in'); io.unobserve(en.target); }
                    });
                }, { threshold: 0.12 });
                rv.forEach(function (el, i) { el.style.transitionDelay = ((i % 4) * 70) + 'ms'; io.observe(el); });
            } else {
                rv.forEach(function (el) { el.classList.add('in'); });
            }
        </script>
    </form>
</body>
</html>
