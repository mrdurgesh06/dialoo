import React, { useContext } from 'react';
import { ArrowLeft, Languages } from 'lucide-react';
import { LangContext } from '../../shared/ui.jsx';
import { back, go } from '../../shared/router.js';
import { CONTACT } from './termsContent.js';
import './terms.css';

/** Public page (no login) for Google Play's account deletion link: #/delete-account */
export default function DeleteAccountPage({ setLang }) {
  const { lang } = useContext(LangContext);
  const hi = lang === 'hi';
  const t = (en, hin) => (hi ? hin : en);
  return (
    <div className="tm-page">
      <header className="tm-top">
        <button type="button" className="tm-back" onClick={() => (window.history.length > 1 ? back() : go('/'))}><ArrowLeft size={18} aria-hidden="true" /><span>{t('Back', 'वापस')}</span></button>
        <img className="tm-logo" src="/dialoo-logo-wide.webp" alt="Dialoo" />
        {setLang && <button type="button" className="tm-lang" onClick={() => setLang(hi ? 'en' : 'hi')} aria-label="Change language"><Languages size={16} aria-hidden="true" />{hi ? 'English' : 'हिन्दी'}</button>}
      </header>
      <div className="tm-wrap">
        <main className="tm-doc">
          <h1>{t('Delete your Dialoo account', 'अपना Dialoo अकाउंट मिटाएँ')}</h1>
          <p className="tm-lead">{t('Dialoo by NarayaniX. You can delete your Customer or Partner account and its personal data at any time.',
            'Dialoo (NarayaniX)। आप कभी भी अपना कस्टमर या पार्टनर अकाउंट और उसकी निजी जानकारी मिटा सकते हैं।')}</p>

          <section className="tm-sec">
            <h2>{t('1. In the Dialoo app', '1. Dialoo ऐप में')}</h2>
            <ul>
              <li>{t('Open Dialoo and sign in.', 'Dialoo खोलें और साइन इन करें।')}</li>
              <li>{t('Go to Profile (Partners: Partner profile).', 'प्रोफ़ाइल पर जाएँ (पार्टनर: पार्टनर प्रोफ़ाइल)।')}</li>
              <li>{t('Tap "Delete account", type DELETE and confirm.', '"अकाउंट मिटाएँ" दबाएँ, DELETE लिखें और पुष्टि करें।')}</li>
            </ul>
          </section>

          <section className="tm-sec">
            <h2>{t('2. On the website', '2. वेबसाइट पर')}</h2>
            <p>{t('Sign in on this website, open Profile, and use "Delete account" in the same way.', 'इस वेबसाइट पर साइन इन करें, प्रोफ़ाइल खोलें और उसी तरह "अकाउंट मिटाएँ" इस्तेमाल करें।')}{' '}
              <a href="#/" onClick={(e) => { e.preventDefault(); go('/'); }}>{t('Go to sign in', 'साइन इन पर जाएँ')}</a></p>
          </section>

          <section className="tm-sec">
            <h2>{t('3. By email', '3. ईमेल से')}</h2>
            <p>{t('If you cannot sign in, email ', 'अगर आप साइन इन नहीं कर पा रहे, तो ')}<a href={`mailto:${CONTACT.email}?subject=Delete%20my%20Dialoo%20account`}>{CONTACT.email}</a>
              {t(' with the subject "Delete my Dialoo account" and your registered mobile number. We will confirm that the number is yours and delete the account within 15 days.',
                ' पर "Delete my Dialoo account" विषय और अपने रजिस्टर्ड मोबाइल नंबर के साथ ईमेल करें। हम नंबर की पुष्टि करके 15 दिन के अंदर अकाउंट मिटा देंगे।')}</p>
          </section>

          <section className="tm-sec">
            <h2>{t('What is deleted', 'क्या मिटाया जाता है')}</h2>
            <ul>
              <li>{t('Your name, mobile number, email and password.', 'आपका नाम, मोबाइल नंबर, ईमेल और पासवर्ड।')}</li>
              <li>{t('Saved addresses, selected location, favourites, profile photo, notifications, devices and sign-in sessions.', 'सेव पते, चुनी लोकेशन, पसंदीदा, प्रोफ़ाइल फ़ोटो, सूचनाएँ, डिवाइस और साइन-इन सेशन।')}</li>
              <li>{t('For Partners: your listing is closed and removed from search, and your business name, description, shop address and live location are removed.',
                'पार्टनर के लिए: आपकी लिस्टिंग बंद होकर सर्च से हट जाती है, और बिज़नेस नाम, विवरण, दुकान का पता और लाइव लोकेशन हटा दिए जाते हैं।')}</li>
            </ul>
            <p>{t('Deletion happens immediately. Profile photo files are removed from storage within a few hours.', 'अकाउंट तुरंत मिट जाता है। प्रोफ़ाइल फ़ोटो की फ़ाइलें कुछ घंटों में स्टोरेज से हटा दी जाती हैं।')}</p>
          </section>

          <section className="tm-sec">
            <h2>{t('What is kept, and why', 'क्या रखा जाता है, और क्यों')}</h2>
            <p>{t('Records of past bookings (service address, amounts, status), payments, invoices, reviews, booking chats, complaints and security logs are kept for as long as tax, legal and dispute-resolution rules require, as described in our Privacy Policy. They are no longer linked to your name or mobile number.',
              'पुरानी बुकिंग (सर्विस का पता, राशि, स्थिति), भुगतान, इनवॉइस, रिव्यू, बुकिंग चैट, शिकायतें और सुरक्षा लॉग टैक्स, कानून और विवाद-निपटारे के नियमों के अनुसार रखे जाते हैं, जैसा गोपनीयता नीति में लिखा है। ये अब आपके नाम या मोबाइल नंबर से नहीं जुड़े रहते।')}</p>
            <p>{t('Active bookings must be completed or cancelled before the account can be deleted.', 'अकाउंट मिटाने से पहले चालू बुकिंग पूरी या रद्द करनी होगी।')}</p>
          </section>

          <footer className="tm-foot">
            <p>{CONTACT.owner} · {CONTACT.place}</p>
            <p><a href={`mailto:${CONTACT.email}`}>{CONTACT.email}</a></p>
            <div className="tm-links"><button type="button" onClick={() => go('/terms?tab=privacy')}>{t('Privacy Policy', 'गोपनीयता नीति')}</button></div>
          </footer>
        </main>
      </div>
    </div>
  );
}
