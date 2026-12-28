import React, {useEffect, useRef, useState} from 'react';
import {ArrowLeft, ArrowRight, BadgeCheck, Bell, Briefcase, CheckCircle2, ChevronDown, ClipboardList, Download, Eye, EyeOff, Globe, House, Languages, Layers, Lock, MapPin, MessageCircle, Pencil, Search, ShieldCheck, Smartphone, Star, UserRound, Zap} from 'lucide-react';
import {authApi} from '../../shared/api.js';
import {isNative} from '../../shared/native.js';
import {TERMS_VERSION} from '../legal/termsContent.js';
import './login.css';

const COPY = {
  en: {
    navHome: 'Home', navFeatures: 'Features', navHow: 'How it Works', navPro: 'For Professionals', navPricing: 'Pricing', getApp: 'Get the App', installHelp: 'Open your browser menu and choose “Add to Home screen” to install Dialoo.',
    pill: 'All-in-One Local Services Platform', h1a: 'Local help,', h1b: 'when you ', h1c: 'need it.', heroSub: 'Find trusted local professionals, book services in a few taps, and get work done at your doorstep.',
    f1: 'Verified Professionals', f1s: 'Trusted & checked by Dialoo', f2: 'Quick Booking', f2s: 'Book in just a few taps', f3: 'Safe & Private', f3s: 'Your number stays secure', f4: 'Local & Reliable', f4s: 'Support from nearby experts',
    howTitle: 'How it works', h1t: 'Choose a service', h1s: 'Pick from 40+ local categories', h2t: 'Book a professional', h2s: 'Compare, chat and confirm', h3t: 'Get it done', h3s: 'Track arrival, pay after the work',
    s1: '40+', s1l: 'Service categories', s2: 'All UP', s2l: 'Cities covered', s3: 'हिन्दी + EN', s3l: 'Two languages', s4: 'OTP', s4l: 'Secure login',
    title: 'Welcome to Dialoo', sub: 'Book local services or offer your skills. Let’s get started!', titleNew: 'Create your account', subNew: 'Enter your mobile number. We’ll send an OTP and set up your account.',
    newUser: 'New User? Sign Up', oldUser: 'Have an account? Log in',
    customer: 'Customer', customerSub: 'Book services', partner: 'Dialoo Partner', partnerSub: 'Get work & grow', loginAs: 'Log in as',
    partnerNote: 'Free for Partners during launch. Paid plans may start later, with at least 30 days’ notice.', partnerNoteLink: 'Partner Terms',
    mobile: 'Mobile number', mobilePh: '10-digit mobile number', send: 'Send OTP', sending: 'Sending…',
    otpTitle: 'Verify your number', otpSub: 'Enter the 6-digit code sent to', verify: 'Verify & continue', verifying: 'Verifying…',
    change: 'Change number', resendIn: 'Resend OTP in', resend: 'Resend OTP', expires: 'Code is valid for 5 minutes.',
    nameTitle: 'One last step', nameSub: 'What should we call you?', name: 'Your name', namePh: 'Full name', cont: 'Continue', skip: 'Skip for now',
    usePwd: 'Log in with password instead', useOtp: 'Use OTP instead', pwd: 'Password', pwdPh: 'Enter your password', login: 'Log in', loggingIn: 'Logging in…',
    google: 'Continue with Google', soon: 'Soon', guest: 'Continue as Guest', partnerInfo: 'How the Partner program works', or: 'or',
    privacy: 'Your number stays private and secure', secure: 'Secured with one-time password',
    termsPre: 'By continuing you agree to Dialoo’s', terms: 'Terms of Use', and: 'and', privacyPolicy: 'Privacy Policy',
    badMobile: 'Enter a valid 10-digit mobile number starting with 6, 7, 8 or 9.', badOtp: 'Enter all 6 digits of the OTP.', devHint: 'Development mode — your OTP is', fill: 'Autofill',
    mobileOrEmail: 'Mobile number or email address', forgot: 'Forgot password?', back: 'Back to login',
  },
  hi: {
    navHome: 'होम', navFeatures: 'फ़ीचर', navHow: 'कैसे काम करता है', navPro: 'प्रोफेशनल्स के लिए', navPricing: 'प्राइसिंग', getApp: 'ऐप पाएँ', installHelp: 'ब्राउज़र मेन्यू खोलकर “Add to Home screen” चुनें और Dialoo इंस्टॉल करें।',
    pill: 'ऑल-इन-वन लोकल सर्विस प्लेटफ़ॉर्म', h1a: 'लोकल मदद,', h1b: 'जब ', h1c: 'ज़रूरत हो।', heroSub: 'भरोसेमंद लोकल प्रोफेशनल खोजें, कुछ ही टैप में बुक करें, और काम अपने दरवाज़े पर करवाएँ।',
    f1: 'वेरिफ़ाइड प्रोफेशनल', f1s: 'Dialoo द्वारा जाँचे हुए', f2: 'तुरंत बुकिंग', f2s: 'बस कुछ टैप में बुक करें', f3: 'सुरक्षित और निजी', f3s: 'आपका नंबर सुरक्षित रहता है', f4: 'लोकल और भरोसेमंद', f4s: 'आस-पास के एक्सपर्ट से मदद',
    howTitle: 'कैसे काम करता है', h1t: 'सर्विस चुनें', h1s: '40+ लोकल श्रेणियों में से', h2t: 'प्रोफेशनल बुक करें', h2s: 'देखें, चैट करें, कन्फ़र्म करें', h3t: 'काम करवाएँ', h3s: 'आगमन ट्रैक करें, काम के बाद भुगतान',
    s1: '40+', s1l: 'सर्विस श्रेणियाँ', s2: 'पूरा UP', s2l: 'शहर शामिल', s3: 'हिन्दी + EN', s3l: 'दो भाषाएँ', s4: 'OTP', s4l: 'सुरक्षित लॉगिन',
    title: 'Dialoo में आपका स्वागत है', sub: 'लोकल सर्विस बुक करें या अपना हुनर दिखाएँ। चलिए शुरू करें!', titleNew: 'अपना अकाउंट बनाएँ', subNew: 'अपना मोबाइल नंबर डालें। हम OTP भेजकर अकाउंट बना देंगे।',
    newUser: 'नए हैं? साइन अप', oldUser: 'अकाउंट है? लॉग इन',
    customer: 'कस्टमर', customerSub: 'सर्विस बुक करें', partner: 'Dialoo पार्टनर', partnerSub: 'काम पाएँ, आगे बढ़ें', loginAs: 'लॉगिन का प्रकार',
    partnerNote: 'लॉन्च के दौरान पार्टनर के लिए फ़्री। पेड प्लान बाद में आ सकते हैं, कम से कम 30 दिन की सूचना के साथ।', partnerNoteLink: 'पार्टनर शर्तें',
    mobile: 'मोबाइल नंबर', mobilePh: '10 अंकों का मोबाइल नंबर', send: 'OTP भेजें', sending: 'भेजा जा रहा है…',
    otpTitle: 'अपना नंबर वेरिफ़ाई करें', otpSub: 'इस नंबर पर भेजा गया 6 अंकों का कोड डालें', verify: 'वेरिफ़ाई करें', verifying: 'जाँच हो रही है…',
    change: 'नंबर बदलें', resendIn: 'दोबारा OTP भेजें', resend: 'OTP दोबारा भेजें', expires: 'कोड 5 मिनट तक मान्य है।',
    nameTitle: 'बस एक आख़िरी स्टेप', nameSub: 'हम आपको किस नाम से बुलाएँ?', name: 'आपका नाम', namePh: 'पूरा नाम', cont: 'आगे बढ़ें', skip: 'अभी छोड़ें',
    usePwd: 'पासवर्ड से लॉग इन करें', useOtp: 'OTP से लॉग इन करें', pwd: 'पासवर्ड', pwdPh: 'अपना पासवर्ड डालें', login: 'लॉग इन', loggingIn: 'लॉग इन हो रहा है…',
    google: 'Google से जारी रखें', soon: 'जल्द', guest: 'गेस्ट की तरह देखें', partnerInfo: 'पार्टनर प्रोग्राम कैसे काम करता है', or: 'या',
    privacy: 'आपका नंबर सुरक्षित और निजी रहता है', secure: 'वन-टाइम पासवर्ड से सुरक्षित',
    termsPre: 'आगे बढ़कर आप Dialoo की', terms: 'उपयोग की शर्तें', and: 'और', privacyPolicy: 'गोपनीयता नीति',
    badMobile: '6, 7, 8 या 9 से शुरू होने वाला सही 10 अंकों का नंबर डालें।', badOtp: 'OTP के सभी 6 अंक डालें।', devHint: 'डेवलपमेंट मोड — आपका OTP है', fill: 'भरें',
    mobileOrEmail: 'मोबाइल नंबर या ईमेल', forgot: 'पासवर्ड भूल गए?', back: 'लॉगिन पर वापस',
  },
};
// hi: terms line reads "…Dialoo की [उपयोग की शर्तें] और [गोपनीयता नीति] से सहमत होते हैं।"
const AGREE_TAIL = {en: '.', hi: ' से सहमत होते हैं।'};

const GoogleG = () => (
  <svg width="20" height="20" viewBox="0 0 48 48" aria-hidden="true"><path fill="#EA4335" d="M24 9.5c3.5 0 6.6 1.2 9 3.5l6.7-6.7C35.6 2.4 30.2 0 24 0 14.6 0 6.5 5.4 2.6 13.2l7.8 6C12.3 13.5 17.7 9.5 24 9.5z"/><path fill="#4285F4" d="M46.5 24.5c0-1.6-.1-3.1-.4-4.5H24v9h12.7c-.6 3-2.2 5.5-4.7 7.2l7.6 5.9c4.4-4.1 6.9-10.1 6.9-17.6z"/><path fill="#FBBC05" d="M10.4 28.8A14.5 14.5 0 0 1 9.5 24c0-1.7.3-3.3.9-4.8l-7.8-6A24 24 0 0 0 0 24c0 3.9.9 7.5 2.6 10.8l7.8-6z"/><path fill="#34A853" d="M24 48c6.5 0 11.9-2.1 15.9-5.8l-7.6-5.9c-2.1 1.4-4.9 2.3-8.3 2.3-6.3 0-11.7-4-13.6-9.8l-7.8 6C6.5 42.6 14.6 48 24 48z"/></svg>
);

function PhoneMock() {
  const svc = [['electrician', 'Electrician'], ['plumber', 'Plumber'], ['ac-appliance-repair', 'AC Service'], ['carpenter', 'Carpenter'], ['house-cleaning', 'Cleaning'], ['painter', 'Painting'], ['ro-water-purifier', 'RO Service'], ['tutor', 'Tutor']];
  const jobs = [['ac-appliance-repair', 'AC Service', 'Tomorrow, 11:00 AM', 'Confirmed', 'ok'], ['plumber', 'Plumber', '21 Nov, 3:00 PM', 'In Progress', 'warn'], ['electrician', 'Electrician', '18 Nov, 10:00 AM', 'Completed', 'done']];
  return (
    <div className="lg-phones" aria-hidden="true">
      <div className="lg-ph lg-ph-side">
        <div className="lg-ph-notch"/>
        <div className="lg-ph-body">
          <b className="lg-ph-h">My Bookings</b>
          <div className="lg-ph-tabs"><i className="on">Upcoming</i><i>Completed</i><i>Cancelled</i></div>
          {jobs.map(([ic, n, w, s, k]) => (
            <div className="lg-ph-job" key={n}><img src={`/service-icons/${ic}.webp`} alt="" loading="lazy"/><div><b>{n}</b><small>{w}</small></div><em className={k}>{s}</em></div>
          ))}
        </div>
      </div>
      <div className="lg-ph lg-ph-main">
        <div className="lg-ph-notch"/>
        <div className="lg-ph-body">
          <div className="lg-ph-bar"><img src="/dialoo-logo-wide.webp" alt="" loading="lazy"/><Bell size={13}/></div>
          <div className="lg-ph-loc"><MapPin size={11}/> Sahaswan, Budaun <ChevronDown size={10}/></div>
          <div className="lg-ph-search"><Search size={12}/> Search for services…</div>
          <div className="lg-ph-hero"><div><b>Home Services<br/>at Your Doorstep</b><small>Book verified professionals near you.</small></div><img src="/service-icons/home-maintenance.webp" alt="" loading="lazy"/></div>
          <div className="lg-ph-row"><b>Popular Services</b><span>View All ›</span></div>
          <div className="lg-ph-grid">{svc.map(([ic, n]) => <div key={n}><img src={`/service-icons/${ic}.webp`} alt="" loading="lazy"/><small>{n}</small></div>)}</div>
        </div>
        <div className="lg-ph-nav"><span className="on"><House size={14}/>Home</span><span><ClipboardList size={14}/>Bookings</span><span><MessageCircle size={14}/>Chat</span><span><UserRound size={14}/>Profile</span></div>
      </div>
    </div>
  );
}

const Skyline = () => (
  <svg className="lg-sky" viewBox="0 0 900 120" preserveAspectRatio="xMinYMax slice" aria-hidden="true">
    <g fill="#eaf1ff" stroke="#bdd0f7" strokeWidth="1.5" strokeLinejoin="round">
      <rect x="20" y="40" width="70" height="80" rx="3"/><rect x="110" y="20" width="60" height="100" rx="3"/><rect x="190" y="62" width="64" height="58" rx="3"/>
      <rect x="300" y="48" width="70" height="72" rx="3"/><path d="M392 120V72h96v48M386 72l54-22 54 22z"/>
      <rect x="520" y="12" width="64" height="108" rx="3"/><rect x="610" y="56" width="70" height="64" rx="3"/><rect x="705" y="30" width="62" height="90" rx="3"/>
      <circle cx="270" cy="70" r="20"/><circle cx="500" cy="82" r="16"/><circle cx="790" cy="62" r="24"/><circle cx="860" cy="84" r="16"/>
    </g>
    <g stroke="#bdd0f7" strokeWidth="2.5" fill="none" strokeLinecap="round">
      <path d="M270 90v30M500 98v22M790 86v34M860 100v20"/>
      <path d="M36 62h10M54 62h10M36 80h10M54 80h10M126 40h10M144 40h10M126 60h10M144 60h10M126 80h10M144 80h10M536 34h10M554 34h10M536 56h10M554 56h10M536 78h10M554 78h10"/>
    </g>
  </svg>
);

// Create Account / Log in / account completion copy (kept apart from the landing-page copy above).
const AUTH = {
  en: {
    tabLogin: 'Log in', tabSignup: 'Create account', methodPwd: 'Password', methodOtp: 'OTP',
    signupTitle: 'Create your Dialoo account', signupSub: 'We’ll verify your mobile number with an OTP before your account is created.',
    loginTitle: 'Welcome back', loginSub: 'Log in to book services or manage your work.',
    fullName: 'Full name', fullNamePh: 'Your full name', email: 'Email', optional: 'optional', emailPh: 'name@example.com',
    newPwd: 'Password', newPwdPh: 'At least 8 characters, letters and numbers', confirmPwd: 'Confirm password', confirmPwdPh: 'Re-enter your password',
    agree: 'I agree to the', create: 'Create account', creating: 'Creating…',
    needName: 'Enter your full name (at least 2 characters).', needEmail: 'Enter a valid email address or leave it empty.',
    needPwd: 'Use at least 8 characters with a letter and a number.', pwdMismatch: 'Passwords do not match.', needTerms: 'Please accept the Terms of Use and Privacy Policy.',
    strength: ['Too weak', 'Weak', 'Fair', 'Good', 'Strong'],
    notRegistered: 'This number is not registered yet.', createWith: 'Create an account', haveAccount: 'Already registered?', logInNow: 'Log in',
    regOtpTitle: 'Verify your mobile number', regOtpNote: 'Your account is created only after this code is verified.',
    expired: 'This sign-up has expired. Please fill in your details again.',
    completeTitle: 'Complete your account', completeSub: 'Your account was created with OTP only. Add your name and set a password to continue.',
    completeName: 'Confirm your name and add an email if you like.', save: 'Save and continue', saving: 'Saving…', logout: 'Log out',
    forgotTitle: 'Forgot password', forgotSub: 'We’ll send a reset code to your registered mobile number.', registered: 'Registered mobile number', sendReset: 'Send reset code',
    resetTitle: 'Reset password', resetSub: (m) => `If +91 ${m} has a Dialoo account, a code was sent to it. Enter it and choose a new password.`, code: '6-digit code', resetBtn: 'Reset password', resetDone: 'Password reset. Please log in with your new password.',
    show: 'Show or hide password',
  },
  hi: {
    tabLogin: 'लॉग इन', tabSignup: 'अकाउंट बनाएँ', methodPwd: 'पासवर्ड', methodOtp: 'OTP',
    signupTitle: 'अपना Dialoo अकाउंट बनाएँ', signupSub: 'अकाउंट बनने से पहले हम OTP से आपका मोबाइल नंबर वेरिफ़ाई करेंगे।',
    loginTitle: 'फिर से स्वागत है', loginSub: 'सर्विस बुक करने या अपना काम संभालने के लिए लॉग इन करें।',
    fullName: 'पूरा नाम', fullNamePh: 'आपका पूरा नाम', email: 'ईमेल', optional: 'वैकल्पिक', emailPh: 'name@example.com',
    newPwd: 'पासवर्ड', newPwdPh: 'कम से कम 8 अक्षर, अक्षर और अंक दोनों', confirmPwd: 'पासवर्ड दोबारा', confirmPwdPh: 'पासवर्ड फिर से डालें',
    agree: 'मैं सहमत हूँ —', create: 'अकाउंट बनाएँ', creating: 'बन रहा है…',
    needName: 'अपना पूरा नाम डालें (कम से कम 2 अक्षर)।', needEmail: 'सही ईमेल डालें या खाली छोड़ दें।',
    needPwd: 'कम से कम 8 अक्षर रखें, जिसमें एक अक्षर और एक अंक हो।', pwdMismatch: 'दोनों पासवर्ड एक जैसे नहीं हैं।', needTerms: 'कृपया उपयोग की शर्तें और गोपनीयता नीति स्वीकार करें।',
    strength: ['बहुत कमज़ोर', 'कमज़ोर', 'ठीक', 'अच्छा', 'मज़बूत'],
    notRegistered: 'यह नंबर अभी पंजीकृत नहीं है।', createWith: 'अकाउंट बनाएँ', haveAccount: 'पहले से पंजीकृत हैं?', logInNow: 'लॉग इन करें',
    regOtpTitle: 'अपना मोबाइल नंबर वेरिफ़ाई करें', regOtpNote: 'यह कोड वेरिफ़ाई होने के बाद ही आपका अकाउंट बनेगा।',
    expired: 'साइन-अप की समय-सीमा खत्म हो गई। कृपया जानकारी फिर से भरें।',
    completeTitle: 'अपना अकाउंट पूरा करें', completeSub: 'आपका अकाउंट सिर्फ़ OTP से बना था। आगे बढ़ने के लिए नाम डालें और पासवर्ड सेट करें।',
    completeName: 'अपना नाम जाँचें और चाहें तो ईमेल जोड़ें।', save: 'सेव करें और आगे बढ़ें', saving: 'सेव हो रहा है…', logout: 'लॉग आउट',
    forgotTitle: 'पासवर्ड भूल गए', forgotSub: 'आपके पंजीकृत मोबाइल नंबर पर रीसेट कोड भेजा जाएगा।', registered: 'पंजीकृत मोबाइल नंबर', sendReset: 'रीसेट कोड भेजें',
    resetTitle: 'पासवर्ड रीसेट करें', resetSub: (m) => `अगर +91 ${m} पर Dialoo अकाउंट है, तो उस पर कोड भेजा गया है। कोड डालें और नया पासवर्ड चुनें।`, code: '6 अंकों का कोड', resetBtn: 'पासवर्ड रीसेट करें', resetDone: 'पासवर्ड रीसेट हो गया। नए पासवर्ड से लॉग इन करें।',
    show: 'पासवर्ड दिखाएँ या छिपाएँ',
  },
};

const EMAIL_RE = /^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/;
const REG_KEY = 'dialoo-registration';
/** Same rules as the server (PasswordPolicy.checkAccount); the server always re-checks. */
export function passwordProblem(pw, mobile) {
  if (!pw || pw.length < 8 || !/[A-Za-z]/.test(pw) || !/[0-9]/.test(pw)) return 'weak';
  if (pw !== pw.trim()) return 'weak';
  if (mobile && /^[6-9][0-9]{9}$/.test(mobile) && pw.replace(/[^0-9]/g, '').includes(mobile)) return 'weak';
  return '';
}
export function passwordScore(pw) {
  if (!pw) return 0;
  let s = 0;
  if (pw.length >= 8) s++;
  if (/[A-Za-z]/.test(pw) && /[0-9]/.test(pw)) s++;
  if (/[a-z]/.test(pw) && /[A-Z]/.test(pw)) s++;
  if (/[^A-Za-z0-9]/.test(pw) || pw.length >= 12) s++;
  return pw.length < 8 ? Math.min(s, 1) : s;
}

function PasswordField({id, label, value, onChange, placeholder, show, setShow, autoComplete, invalid, describedBy, a}) {
  return <>
    <label className="lg-label" htmlFor={id}>{label}</label>
    <div className={'lg-pwd' + (invalid ? ' lg-invalid' : '')}>
      <Lock size={17} aria-hidden="true"/>
      <input id={id} type={show ? 'text' : 'password'} autoComplete={autoComplete} value={value} maxLength={72} aria-invalid={invalid || undefined} aria-describedby={describedBy}
        onChange={e => onChange(e.target.value)} placeholder={placeholder}/>
      <button type="button" onClick={() => setShow(!show)} aria-label={a.show} aria-pressed={show}>{show ? <EyeOff size={17}/> : <Eye size={17}/>}</button>
    </div>
  </>;
}

const FieldError = ({id, msg}) => msg ? <p className="lg-ferr" id={id} role="alert">{msg}</p> : null;

export default function LoginPage({lang, setLang, onSuccess: onSuccessRaw, onGuest, completeUser, onLogout}) {
  const t = COPY[lang] || COPY.en;
  const a = AUTH[lang] || AUTH.en;
  // "Become a Dialoo Partner" links open #/become-provider: start on the Partner side.
  const [intent, setIntent] = useState(() => (window.location.hash.startsWith('#/become-provider') || localStorage.getItem('dialoo-intent') === 'provider' ? 'provider' : 'customer'));
  const isPartner = intent === 'provider';
  const actor = isPartner ? 'PROVIDER' : 'CUSTOMER';
  const pick = (v) => { setIntent(v); localStorage.setItem('dialoo-intent', v); setError(''); };
  const hi = lang === 'hi';
  // screen: login | signup | otp | complete | forgot | reset
  const [screen, setScreen] = useState(completeUser ? 'complete' : (window.location.hash.startsWith('#/signup') ? 'signup' : 'login'));
  const [method, setMethod] = useState('otp');      // login method: otp | password
  const [otpFlow, setOtpFlow] = useState('login');  // which OTP the code screen verifies: login | register
  const [mobile, setMobile] = useState('');
  const [identifier, setIdentifier] = useState(''); // password login: mobile or email
  const [password, setPassword] = useState(''); const [showPwd, setShowPwd] = useState(false);
  const [reg, setReg] = useState({fullName: '', email: '', password: '', confirm: '', terms: false});
  const [fieldErr, setFieldErr] = useState({});
  const [registrationId, setRegistrationId] = useState('');
  const [done, setDone] = useState(null);           // sign-in result held while a legacy account completes its profile
  const [profile, setProfile] = useState(() => ({fullName: completeUser && completeUser.full_name !== 'Dialoo User' ? completeUser.full_name || '' : '', email: completeUser?.email || '', password: '', confirm: ''}));
  const [hasPassword, setHasPassword] = useState(!!completeUser?.has_password);
  const [resetOtp, setResetOtp] = useState(''); const [newPassword, setNewPassword] = useState(''); const [newConfirm, setNewConfirm] = useState('');
  const [digits, setDigits] = useState(['', '', '', '', '', '']);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(''); const [notice, setNotice] = useState(''); const [shake, setShake] = useState(false);
  const [notRegistered, setNotRegistered] = useState(false);
  const [resendIn, setResendIn] = useState(0);
  const [devOtp, setDevOtp] = useState('');
  const [installEvt, setInstallEvt] = useState(null); const [hint, setHint] = useState(false);
  const boxes = useRef([]); const cardRef = useRef(null);

  useEffect(() => { if (resendIn <= 0) return; const id = setTimeout(() => setResendIn(s => s - 1), 1000); return () => clearTimeout(id); }, [resendIn]);
  useEffect(() => { if (screen === 'otp') setTimeout(() => boxes.current[0]?.focus(), 60); }, [screen]);
  useEffect(() => { const h = (e) => { e.preventDefault(); setInstallEvt(e); }; window.addEventListener('beforeinstallprompt', h); return () => window.removeEventListener('beforeinstallprompt', h); }, []);
  // Resume a sign-up that was waiting for its OTP (page reload, app switch to read the SMS).
  useEffect(() => {
    if (completeUser) return;
    let saved; try { saved = JSON.parse(sessionStorage.getItem(REG_KEY) || 'null'); } catch { saved = null; }
    if (!saved?.id) return;
    authApi.registerStatus(saved.id).then(s => {
      setRegistrationId(saved.id); setMobile(s.mobile); setIntent(s.actor === 'PROVIDER' ? 'provider' : 'customer'); setOtpFlow('register'); setScreen('otp');
    }).catch(() => sessionStorage.removeItem(REG_KEY));
  }, []); // eslint-disable-line

  const validMobile = /^[6-9][0-9]{9}$/.test(mobile);
  const otpValue = digits.join('');
  function fail(msg) { setError(msg); setNotice(''); setShake(true); setTimeout(() => setShake(false), 450); }
  const clear = () => { setError(''); setNotice(''); setNotRegistered(false); setFieldErr({}); };
  const go = (s) => { clear(); setScreen(s); };
  const scrollTo = (id) => document.getElementById(id)?.scrollIntoView({behavior: 'smooth', block: 'start'});
  const toTop = () => window.scrollTo({top: 0, behavior: 'smooth'});
  const forPros = () => { pick('provider'); cardRef.current?.scrollIntoView({behavior: 'smooth', block: 'center'}); };
  async function getApp() { if (installEvt) { installEvt.prompt(); setInstallEvt(null); } else setHint(h => !h); }

  /** Every successful sign-in passes through here: legacy accounts complete their profile before entering the app. */
  function finish(r) {
    sessionStorage.removeItem(REG_KEY);
    if (r.needsCompletion) {
      setDone(r); setHasPassword(!!r.user?.has_password);
      setProfile(p => ({...p, fullName: r.user?.full_name && r.user.full_name !== 'Dialoo User' ? r.user.full_name : '', email: r.user?.email || ''}));
      go('complete'); return;
    }
    onSuccessRaw(r.user, intent);
  }

  // ---- OTP login (registered numbers only) ----
  async function sendLoginOtp(e) {
    e?.preventDefault(); clear();
    if (!validMobile) return fail(t.badMobile);
    setBusy(true);
    try {
      const r = await authApi.requestOtp(mobile);
      setOtpFlow('login'); setDevOtp(r.devOtp || ''); setDigits(['', '', '', '', '', '']); setResendIn(r.resendInSeconds || 30); setScreen('otp');
    } catch (err) {
      if (err.authCode === 'NOT_REGISTERED') { setNotRegistered(true); setError(a.notRegistered); return; }
      if (err.status === 429 && err.retryAfter && err.retryAfter <= 120) { setOtpFlow('login'); setResendIn(err.retryAfter); setScreen('otp'); setDigits(['', '', '', '', '', '']); }
      if (err.status !== 429) setDevOtp('');
      fail(err.message);
    } finally { setBusy(false); }
  }

  // ---- Create Account ----
  function validateSignup() {
    const errs = {};
    const name = reg.fullName.trim();
    if (name.length < 2 || !/\p{L}/u.test(name)) errs.fullName = a.needName;
    if (!validMobile) errs.mobile = t.badMobile;
    if (reg.email.trim() && !EMAIL_RE.test(reg.email.trim())) errs.email = a.needEmail;
    if (passwordProblem(reg.password, mobile)) errs.password = a.needPwd;
    if (!errs.password && reg.password !== reg.confirm) errs.confirm = a.pwdMismatch;
    if (!reg.terms) errs.terms = a.needTerms;
    return errs;
  }
  async function startSignup(e) {
    e?.preventDefault(); clear();
    const errs = validateSignup();
    if (Object.keys(errs).length) { setFieldErr(errs); return fail(Object.values(errs)[0]); }
    setBusy(true);
    try {
      const r = await authApi.registerStart({fullName: reg.fullName.trim(), mobile, email: reg.email.trim() || null, password: reg.password, confirmPassword: reg.confirm, acceptedTerms: true, actor});
      setRegistrationId(r.registrationId); sessionStorage.setItem(REG_KEY, JSON.stringify({id: r.registrationId}));
      setOtpFlow('register'); setDevOtp(r.devOtp || ''); setDigits(['', '', '', '', '', '']); setResendIn(r.resendInSeconds || 30); setScreen('otp');
    } catch (err) {
      if (err.authCode === 'ALREADY_REGISTERED') { setFieldErr({mobile: err.message}); setError(err.message); setMethod('password'); setIdentifier(mobile); return; }
      if (err.authCode === 'EMAIL_TAKEN') { setFieldErr({email: err.message}); return fail(err.message); }
      fail(err.message);
    } finally { setBusy(false); }
  }

  async function resend() {
    clear(); setBusy(true);
    try {
      const r = otpFlow === 'register' ? await authApi.registerResend(registrationId, mobile) : await authApi.requestOtp(mobile);
      setDevOtp(r.devOtp || ''); setDigits(['', '', '', '', '', '']); setResendIn(r.resendInSeconds || 30);
    } catch (err) {
      if (err.authCode === 'REGISTRATION_EXPIRED') { sessionStorage.removeItem(REG_KEY); go('signup'); return fail(a.expired); }
      if (err.status === 429 && err.retryAfter) setResendIn(err.retryAfter);
      fail(err.message);
    } finally { setBusy(false); }
  }

  async function verify(code = otpValue) {
    clear();
    if (code.length !== 6) return fail(t.badOtp);
    setBusy(true);
    try {
      const r = otpFlow === 'register' ? await authApi.registerVerify(registrationId, code) : await authApi.verifyOtp(mobile, code, actor);
      finish(r);
    } catch (err) {
      if (err.authCode === 'REGISTRATION_EXPIRED') { sessionStorage.removeItem(REG_KEY); go('signup'); return fail(a.expired); }
      setDigits(['', '', '', '', '', '']); setTimeout(() => boxes.current[0]?.focus(), 30); fail(err.message);
    } finally { setBusy(false); }
  }

  function setDigit(i, v) {
    const d = v.replace(/[^0-9]/g, '').slice(-1); setError('');
    const next = [...digits]; next[i] = d; setDigits(next);
    if (d && i < 5) boxes.current[i + 1]?.focus();
    if (d && i === 5 && next.every(Boolean)) verify(next.join(''));
  }
  function onKey(i, e) {
    if (e.key === 'Backspace' && !digits[i] && i > 0) { boxes.current[i - 1]?.focus(); }
    if (e.key === 'ArrowLeft' && i > 0) boxes.current[i - 1]?.focus();
    if (e.key === 'ArrowRight' && i < 5) boxes.current[i + 1]?.focus();
    if (e.key === 'Enter') verify();
  }
  function onPaste(e) {
    const p = (e.clipboardData.getData('text') || '').replace(/[^0-9]/g, '').slice(0, 6); if (!p) return; e.preventDefault();
    const next = ['', '', '', '', '', ''].map((_, i) => p[i] || ''); setDigits(next);
    boxes.current[Math.min(p.length, 5)]?.focus(); if (p.length === 6) verify(p);
  }

  // ---- Password login ----
  async function passwordLogin(e) {
    e.preventDefault(); clear();
    const id = identifier.trim();
    if (!(/^[6-9][0-9]{9}$/.test(id) || EMAIL_RE.test(id))) return fail(hi ? 'सही मोबाइल नंबर या ईमेल डालें।' : 'Enter a valid mobile number or email address.');
    if (!password) return fail(t.pwdPh);
    setBusy(true);
    try { finish(await authApi.login({phone: id, password, actor})); }
    catch (err) { fail(err.message); } finally { setBusy(false); }
  }

  // ---- Complete a legacy account ----
  async function saveProfile(e) {
    e?.preventDefault(); clear();
    const errs = {};
    const name = profile.fullName.trim();
    if (name.length < 2 || !/\p{L}/u.test(name) || name.toLowerCase() === 'dialoo user') errs.fullName = a.needName;
    if (profile.email.trim() && !EMAIL_RE.test(profile.email.trim())) errs.email = a.needEmail;
    const phone = (done?.user?.phone || completeUser?.phone || '').replace(/[^0-9]/g, '').slice(-10);
    if (!hasPassword || profile.password) {
      if (passwordProblem(profile.password, phone)) errs.password = a.needPwd;
      else if (profile.password !== profile.confirm) errs.confirm = a.pwdMismatch;
    }
    if (Object.keys(errs).length) { setFieldErr(errs); return fail(Object.values(errs)[0]); }
    setBusy(true);
    try {
      const me = await authApi.completeProfile({fullName: name, email: profile.email.trim() || null, password: profile.password || null, confirmPassword: profile.confirm || null});
      const user = {...(done?.user || completeUser || {}), ...me};
      onSuccessRaw(user, user.actor === 'PROVIDER' ? 'provider' : intent);
    } catch (err) {
      if (err.authCode === 'EMAIL_TAKEN') setFieldErr({email: err.message});
      fail(err.message);
    } finally { setBusy(false); }
  }

  // ---- Forgot password ----
  async function requestReset(e) {
    e.preventDefault(); clear();
    if (!validMobile) return fail(t.badMobile);
    setBusy(true);
    try { const r = await authApi.requestPasswordReset(mobile); setDevOtp(r.devOtp || ''); setResendIn(r.resendInSeconds || 30); setResetOtp(''); setNewPassword(''); setNewConfirm(''); setScreen('reset'); }
    catch (err) { fail(err.message || (hi ? 'रीसेट कोड नहीं भेजा जा सका। फिर कोशिश करें।' : 'Could not send the reset code.')); }
    finally { setBusy(false); }
  }
  async function doReset(e) {
    e.preventDefault(); clear();
    if (!/^[0-9]{6}$/.test(resetOtp)) return fail(t.badOtp);
    if (passwordProblem(newPassword, mobile)) { setFieldErr({password: a.needPwd}); return fail(a.needPwd); }
    if (newPassword !== newConfirm) { setFieldErr({confirm: a.pwdMismatch}); return fail(a.pwdMismatch); }
    setBusy(true);
    try {
      await authApi.resetPassword(mobile, resetOtp, newPassword);
      setScreen('login'); setMethod('password'); setIdentifier(mobile); setPassword(''); setNotice(a.resetDone);
    } catch (err) { fail(err.message || (hi ? 'पासवर्ड रीसेट नहीं हो सका।' : 'Password reset failed')); }
    finally { setBusy(false); }
  }

  const spinner = <span className="lg-spin" aria-hidden="true"/>;
  const feats = [[BadgeCheck, t.f1, t.f1s, ''], [Zap, t.f2, t.f2s, ''], [Lock, t.f3, t.f3s, ''], [Star, t.f4, t.f4s, 'gold']];
  const stats = [[Layers, t.s1, t.s1l], [MapPin, t.s2, t.s2l], [Languages, t.s3, t.s3l], [ShieldCheck, t.s4, t.s4l]];
  const score = passwordScore(screen === 'complete' ? profile.password : screen === 'reset' ? newPassword : reg.password);
  const meter = (pw) => pw ? <div className={'lg-meter s' + score} aria-live="polite"><span><i/><i/><i/><i/></span><small>{a.strength[score]}</small></div> : null;
  const setR = (k) => (v) => { setReg(r => ({...r, [k]: v})); setFieldErr(f => ({...f, [k]: undefined})); setError(''); };
  const setP = (k) => (v) => { setProfile(r => ({...r, [k]: v})); setFieldErr(f => ({...f, [k]: undefined})); setError(''); };

  const roleRow = (
    <div className="lg-role" role="radiogroup" aria-label={t.loginAs}>
      <button type="button" role="radio" aria-checked={!isPartner} className={!isPartner ? 'on' : ''} onClick={() => pick('customer')}>
        {!isPartner && <CheckCircle2 className="lg-tick" size={22} aria-hidden="true"/>}<UserRound size={26} aria-hidden="true"/><b>{t.customer}</b><em>{t.customerSub}</em>
      </button>
      <button type="button" role="radio" aria-checked={isPartner} className={isPartner ? 'on' : ''} onClick={() => pick('provider')}>
        {isPartner && <CheckCircle2 className="lg-tick" size={22} aria-hidden="true"/>}<Briefcase size={26} aria-hidden="true"/><b>{t.partner}</b><em>{t.partnerSub}</em>
      </button>
    </div>
  );
  const tabs = (
    <div className="lg-tabs" role="tablist" aria-label="Dialoo">
      <button type="button" role="tab" aria-selected={screen === 'login'} className={screen === 'login' ? 'on' : ''} onClick={() => go('login')}>{a.tabLogin}</button>
      <button type="button" role="tab" aria-selected={screen === 'signup'} className={screen === 'signup' ? 'on' : ''} onClick={() => go('signup')}>{a.tabSignup}</button>
    </div>
  );
  const mobileInput = (id, invalid) => (
    <div className={'lg-phone' + (invalid ? ' lg-invalid' : '')}>
      <span className="lg-cc"><Smartphone size={18} aria-hidden="true"/>+91</span>
      <input id={id} type="tel" inputMode="numeric" autoComplete="tel-national" maxLength={10} aria-invalid={invalid || undefined} aria-describedby={invalid ? id + '-err' : undefined}
        value={mobile} onChange={e => { setMobile(e.target.value.replace(/[^0-9]/g, '').slice(0, 10)); setFieldErr(f => ({...f, mobile: undefined})); setError(''); setNotRegistered(false); }} placeholder={t.mobilePh}/>
      {validMobile && <CheckCircle2 className="lg-ok" size={18} aria-hidden="true"/>}
    </div>
  );
  const termsLinks = <><a href="#/terms">{t.terms}</a>{isPartner && <>, <a href="#/terms?tab=partner">{t.partnerNoteLink}</a></>} {t.and} <a href="#/terms?tab=privacy">{t.privacyPolicy}</a></>;

  return (
    <div className="lg-page">
      <div className="lg-bg" aria-hidden="true"/>
      <header className="lg-nav">
        <button type="button" className="lg-nav-logo" onClick={toTop} aria-label="Dialoo"><img src="/dialoo-logo-wide.webp" alt="Dialoo"/></button>
        <nav className="lg-links" aria-label="Dialoo">
          <button type="button" onClick={toTop}>{t.navHome}</button>
          <button type="button" onClick={() => scrollTo('lg-features')}>{t.navFeatures}</button>
          <button type="button" onClick={() => scrollTo('lg-how')}>{t.navHow}</button>
          <button type="button" onClick={forPros}>{t.navPro}</button>
          <a href="#/terms?tab=partner">{t.navPricing}</a>
        </nav>
        <div className="lg-nav-right">
          <button type="button" className="lg-lang" onClick={() => setLang(lang === 'en' ? 'hi' : 'en')} aria-label={hi ? 'भाषा बदलें' : 'Change language'}><Globe size={16} aria-hidden="true"/><span>{lang === 'en' ? 'English' : 'हिन्दी'}</span><ChevronDown size={14} aria-hidden="true"/></button>
          {!isNative() && <button type="button" className="lg-app" onClick={getApp}><Download size={16} aria-hidden="true"/><span>{t.getApp}</span></button>}
        </div>
        {hint && <p className="lg-hint" role="status">{t.installHelp}</p>}
      </header>

      <div className="lg-shell">
        <section className="lg-hero">
          <div className="lg-copy">
            <span className="lg-pillbadge">{t.pill}</span>
            <h1 className="lg-h1">{t.h1a}<br/>{t.h1b}<em>{t.h1c}<svg viewBox="0 0 200 10" preserveAspectRatio="none" aria-hidden="true"><path d="M2 7c40-6 100-7 196-3" fill="none" stroke="#f5b50a" strokeWidth="3.5" strokeLinecap="round"/></svg></em></h1>
            <p className="lg-hero-sub">{t.heroSub}</p>
            <ul className="lg-feats" id="lg-features">
              {feats.map(([Icon, x, y, c]) => <li key={x}><span className={'lg-ficon ' + c}><Icon size={22} aria-hidden="true"/></span><div><b>{x}</b><small>{y}</small></div></li>)}
            </ul>
          </div>
          <PhoneMock/>
          <div className="lg-how" id="lg-how">
            <h2>{t.howTitle}</h2>
            <ol>
              <li><i>1</i><div><b>{t.h1t}</b><small>{t.h1s}</small></div></li>
              <li><i>2</i><div><b>{t.h2t}</b><small>{t.h2s}</small></div></li>
              <li><i>3</i><div><b>{t.h3t}</b><small>{t.h3s}</small></div></li>
            </ol>
          </div>
          <ul className="lg-stats">
            {stats.map(([Icon, x, y]) => <li key={y}><Icon size={26} aria-hidden="true"/><div><b>{x}</b><small>{y}</small></div></li>)}
          </ul>
        </section>

        <main className="lg-side" ref={cardRef}>
          <div className={'lg-card' + (shake ? ' lg-shake' : '')}>
            {screen === 'login' && (
              <form onSubmit={method === 'otp' ? sendLoginOtp : passwordLogin} noValidate>
                <div className="lg-cardhead"><img className="lg-card-logo" src="/dialoo-logo-wide.webp" alt="Dialoo"/></div>
                {tabs}
                <h2 className="lg-title">{a.loginTitle}<span className="lg-wave" aria-hidden="true"> 👋</span></h2>
                <p className="lg-sub">{a.loginSub}</p>
                {roleRow}
                <div className="lg-seg" role="tablist" aria-label={hi ? 'लॉगिन का तरीका' : 'Login method'}>
                  <button type="button" role="tab" aria-selected={method === 'otp'} className={method === 'otp' ? 'on' : ''} onClick={() => { setMethod('otp'); clear(); }}><Smartphone size={15} aria-hidden="true"/>{a.methodOtp}</button>
                  <button type="button" role="tab" aria-selected={method === 'password'} className={method === 'password' ? 'on' : ''} onClick={() => { setMethod('password'); clear(); if (!identifier && validMobile) setIdentifier(mobile); }}><Lock size={15} aria-hidden="true"/>{a.methodPwd}</button>
                </div>

                {method === 'otp' ? <>
                  <label className="lg-label" htmlFor="lg-mobile">{t.mobile}</label>
                  {mobileInput('lg-mobile', error && !validMobile)}
                </> : <>
                  <label className="lg-label" htmlFor="lg-id">{t.mobileOrEmail}</label>
                  <div className="lg-phone"><UserRound size={18} aria-hidden="true" color="#8892a4"/>
                    <input id="lg-id" type="text" inputMode="email" autoComplete="username" maxLength={190} value={identifier} onChange={e => { setIdentifier(e.target.value.slice(0, 190)); setError(''); }} placeholder={t.mobileOrEmail}/>
                  </div>
                  <PasswordField id="lg-pwd" label={t.pwd} value={password} onChange={v => { setPassword(v); setError(''); }} placeholder={t.pwdPh} show={showPwd} setShow={setShowPwd} autoComplete="current-password" a={a}/>
                </>}

                {notice && <p className="lg-notice" role="status">{notice}</p>}
                <div className="lg-error" role="alert" aria-live="polite">{error}</div>
                {notRegistered && <button type="button" className="lg-ghost lg-cta" onClick={() => go('signup')}><UserRound size={18} aria-hidden="true"/>{a.createWith}</button>}
                <button className="lg-primary" type="submit" disabled={busy}>
                  {busy ? <>{spinner}{method === 'otp' ? t.sending : t.loggingIn}</> : <>{method === 'otp' ? t.send : t.login}<ArrowRight size={18} aria-hidden="true"/></>}
                </button>
                {method === 'password' && <button type="button" className="lg-link" onClick={() => { go('forgot'); if (!validMobile && /^[6-9][0-9]{9}$/.test(identifier.trim())) setMobile(identifier.trim()); }}>{t.forgot}</button>}

                <div className="lg-divider"><span>{t.or}</span></div>
                {isPartner
                  ? <a className="lg-ghost" href="#/terms?tab=partner"><Briefcase size={18} aria-hidden="true"/>{t.partnerInfo}</a>
                  : onGuest && <button type="button" className="lg-ghost" onClick={onGuest}><UserRound size={18} aria-hidden="true"/>{t.guest}</button>}
                <p className="lg-privacy"><Lock size={15} aria-hidden="true"/>{t.privacy}</p>
              </form>
            )}

            {screen === 'signup' && (
              <form onSubmit={startSignup} noValidate className="lg-compact">
                <div className="lg-cardhead"><img className="lg-card-logo" src="/dialoo-logo-wide.webp" alt="Dialoo"/></div>
                {tabs}
                <h2 className="lg-title">{a.signupTitle}</h2>
                <p className="lg-sub">{a.signupSub}</p>
                {roleRow}
                {isPartner && <p className="lg-pnote" role="note"><BadgeCheck size={16} aria-hidden="true"/><span>{t.partnerNote} <a href="#/terms?tab=partner">{t.partnerNoteLink}</a></span></p>}

                <label className="lg-label" htmlFor="lg-name">{a.fullName} <span className="lg-req" aria-hidden="true">*</span></label>
                <div className={'lg-pwd' + (fieldErr.fullName ? ' lg-invalid' : '')}><UserRound size={17} aria-hidden="true"/>
                  <input id="lg-name" autoComplete="name" maxLength={120} required aria-invalid={!!fieldErr.fullName || undefined} aria-describedby={fieldErr.fullName ? 'lg-name-err' : undefined} value={reg.fullName} onChange={e => setR('fullName')(e.target.value)} placeholder={a.fullNamePh}/>
                </div>
                <FieldError id="lg-name-err" msg={fieldErr.fullName}/>

                <label className="lg-label" htmlFor="lg-reg-mobile">{t.mobile} <span className="lg-req" aria-hidden="true">*</span></label>
                {mobileInput('lg-reg-mobile', !!fieldErr.mobile)}
                <FieldError id="lg-reg-mobile-err" msg={fieldErr.mobile}/>

                <label className="lg-label" htmlFor="lg-email">{a.email} <span className="lg-opt">({a.optional})</span></label>
                <div className={'lg-pwd' + (fieldErr.email ? ' lg-invalid' : '')}><Globe size={17} aria-hidden="true"/>
                  <input id="lg-email" type="email" inputMode="email" autoComplete="email" maxLength={190} aria-invalid={!!fieldErr.email || undefined} aria-describedby={fieldErr.email ? 'lg-email-err' : undefined} value={reg.email} onChange={e => setR('email')(e.target.value)} placeholder={a.emailPh}/>
                </div>
                <FieldError id="lg-email-err" msg={fieldErr.email}/>

                <PasswordField id="lg-new-pwd" label={<>{a.newPwd} <span className="lg-req" aria-hidden="true">*</span></>} value={reg.password} onChange={setR('password')} placeholder={a.newPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.password} describedBy="lg-new-pwd-err" a={a}/>
                {meter(reg.password)}
                <FieldError id="lg-new-pwd-err" msg={fieldErr.password}/>
                <PasswordField id="lg-confirm" label={<>{a.confirmPwd} <span className="lg-req" aria-hidden="true">*</span></>} value={reg.confirm} onChange={setR('confirm')} placeholder={a.confirmPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.confirm} describedBy="lg-confirm-err" a={a}/>
                <FieldError id="lg-confirm-err" msg={fieldErr.confirm}/>

                <label className={'lg-check' + (fieldErr.terms ? ' lg-invalid' : '')}>
                  <input type="checkbox" checked={reg.terms} onChange={e => setR('terms')(e.target.checked)} aria-invalid={!!fieldErr.terms || undefined}/>
                  <span>{a.agree} {termsLinks}{AGREE_TAIL[lang] || '.'} <span className="lg-req" aria-hidden="true">*</span></span>
                </label>

                <div className="lg-error" role="alert" aria-live="polite">{error}</div>
                <button className="lg-primary" type="submit" disabled={busy}>{busy ? <>{spinner}{a.creating}</> : <>{a.create}<ArrowRight size={18} aria-hidden="true"/></>}</button>
                <p className="lg-switch">{a.haveAccount} <button type="button" className="lg-inline" onClick={() => go('login')}>{a.logInNow}</button></p>
              </form>
            )}

            {screen === 'otp' && (
              <div>
                <button type="button" className="lg-back" onClick={() => go(otpFlow === 'register' ? 'signup' : 'login')}><ArrowLeft size={16}/>{t.change}</button>
                <div className="lg-icon lg-icon-green"><ShieldCheck size={26}/></div>
                <h1>{otpFlow === 'register' ? a.regOtpTitle : t.otpTitle}</h1>
                <p className="lg-sub">{t.otpSub} <b className="lg-num">+91 {mobile.slice(0, 5)} {mobile.slice(5)}</b>
                  <button type="button" className="lg-edit" onClick={() => go(otpFlow === 'register' ? 'signup' : 'login')} aria-label={t.change}><Pencil size={13}/></button></p>
                <p className="lg-as">{isPartner ? <Briefcase size={14} aria-hidden="true"/> : <UserRound size={14} aria-hidden="true"/>}{isPartner ? t.partner : t.customer}</p>

                <div className="lg-otp" onPaste={onPaste} role="group" aria-label={hi ? 'एक बार का पासवर्ड' : 'One-time password'}>
                  {digits.map((d, i) => (
                    <input key={i} ref={el => boxes.current[i] = el} className={d ? 'filled' : ''} type="text" inputMode="numeric" pattern="[0-9]*" maxLength={1}
                      autoComplete={i === 0 ? 'one-time-code' : 'off'} aria-label={hi ? `अंक ${i + 1}` : `Digit ${i + 1}`} value={d} disabled={busy}
                      onChange={e => setDigit(i, e.target.value)} onKeyDown={e => onKey(i, e)} onFocus={e => e.target.select()}/>
                  ))}
                </div>

                {devOtp && <div className="lg-dev">{t.devHint} <b>{devOtp}</b><button type="button" onClick={() => { setDigits(devOtp.split('')); verify(devOtp); }}>{t.fill}</button></div>}

                <div className="lg-error" role="alert" aria-live="polite">{error}</div>
                <button className="lg-primary" type="button" onClick={() => verify()} disabled={busy || otpValue.length !== 6}>
                  {busy ? <>{spinner}{t.verifying}</> : <>{t.verify}<ArrowRight size={18}/></>}
                </button>

                <div className="lg-resend" aria-live="polite">
                  {resendIn > 0 ? <span>{t.resendIn} <b>{Math.floor(resendIn / 60)}:{String(resendIn % 60).padStart(2, '0')}</b></span>
                    : <button type="button" className="lg-link" onClick={resend} disabled={busy}>{t.resend}</button>}
                </div>
                <p className="lg-note">{t.expires}{otpFlow === 'register' && <> {a.regOtpNote}</>}</p>
              </div>
            )}

            {screen === 'complete' && (
              <form onSubmit={saveProfile} noValidate className="lg-compact">
                <div className="lg-icon lg-icon-green"><CheckCircle2 size={26}/></div>
                <h1>{a.completeTitle}</h1>
                <p className="lg-sub">{hasPassword ? a.completeName : a.completeSub}</p>
                <label className="lg-label" htmlFor="lg-c-name">{a.fullName} <span className="lg-req" aria-hidden="true">*</span></label>
                <div className={'lg-pwd' + (fieldErr.fullName ? ' lg-invalid' : '')}><UserRound size={17} aria-hidden="true"/>
                  <input id="lg-c-name" autoFocus autoComplete="name" maxLength={120} aria-invalid={!!fieldErr.fullName || undefined} value={profile.fullName} onChange={e => setP('fullName')(e.target.value)} placeholder={a.fullNamePh}/>
                </div>
                <FieldError id="lg-c-name-err" msg={fieldErr.fullName}/>
                <label className="lg-label" htmlFor="lg-c-email">{a.email} <span className="lg-opt">({a.optional})</span></label>
                <div className={'lg-pwd' + (fieldErr.email ? ' lg-invalid' : '')}><Globe size={17} aria-hidden="true"/>
                  <input id="lg-c-email" type="email" autoComplete="email" maxLength={190} value={profile.email} onChange={e => setP('email')(e.target.value)} placeholder={a.emailPh}/>
                </div>
                <FieldError id="lg-c-email-err" msg={fieldErr.email}/>
                {!hasPassword && <>
                  <PasswordField id="lg-c-pwd" label={<>{a.newPwd} <span className="lg-req" aria-hidden="true">*</span></>} value={profile.password} onChange={setP('password')} placeholder={a.newPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.password} a={a}/>
                  {meter(profile.password)}
                  <FieldError id="lg-c-pwd-err" msg={fieldErr.password}/>
                  <PasswordField id="lg-c-confirm" label={<>{a.confirmPwd} <span className="lg-req" aria-hidden="true">*</span></>} value={profile.confirm} onChange={setP('confirm')} placeholder={a.confirmPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.confirm} a={a}/>
                  <FieldError id="lg-c-confirm-err" msg={fieldErr.confirm}/>
                </>}
                <div className="lg-error" role="alert" aria-live="polite">{error}</div>
                <button className="lg-primary" type="submit" disabled={busy}>{busy ? <>{spinner}{a.saving}</> : <>{a.save}<ArrowRight size={18}/></>}</button>
                {onLogout && <button type="button" className="lg-link" onClick={onLogout}>{a.logout}</button>}
              </form>
            )}

            {screen === 'forgot' && (
              <form onSubmit={requestReset} noValidate>
                <button type="button" className="lg-back" onClick={() => go('login')}><ArrowLeft size={16}/> {t.back}</button>
                <div className="lg-icon"><Lock size={26}/></div><h1>{a.forgotTitle}</h1><p className="lg-sub">{a.forgotSub}</p>
                <label className="lg-label" htmlFor="lg-reset-mobile">{a.registered}</label>
                {mobileInput('lg-reset-mobile', error && !validMobile)}
                <div className="lg-error" role="alert">{error}</div>
                <button className="lg-primary" disabled={busy}>{busy ? <>{spinner}{t.sending}</> : <>{a.sendReset}<ArrowRight size={17}/></>}</button>
              </form>
            )}
            {screen === 'reset' && (
              <form onSubmit={doReset} noValidate className="lg-compact">
                <button type="button" className="lg-back" onClick={() => go('forgot')}><ArrowLeft size={16}/> {hi ? 'वापस' : 'Back'}</button>
                <div className="lg-icon lg-icon-green"><ShieldCheck size={26}/></div><h1>{a.resetTitle}</h1><p className="lg-sub">{a.resetSub(mobile)}</p>
                {devOtp && <div className="lg-dev">{t.devHint} <b>{devOtp}</b></div>}
                <label className="lg-label" htmlFor="lg-reset-code">{a.code}</label>
                <input id="lg-reset-code" className="lg-reset-input" inputMode="numeric" autoComplete="one-time-code" maxLength={6} value={resetOtp} onChange={e => setResetOtp(e.target.value.replace(/[^0-9]/g, '').slice(0, 6))} placeholder="123456"/>
                <PasswordField id="lg-reset-password" label={a.newPwd} value={newPassword} onChange={v => { setNewPassword(v); setFieldErr({}); }} placeholder={a.newPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.password} a={a}/>
                {meter(newPassword)}
                <PasswordField id="lg-reset-confirm" label={a.confirmPwd} value={newConfirm} onChange={v => { setNewConfirm(v); setFieldErr({}); }} placeholder={a.confirmPwdPh} show={showPwd} setShow={setShowPwd} autoComplete="new-password" invalid={!!fieldErr.confirm} a={a}/>
                <div className="lg-error" role="alert">{error}</div>
                <button className="lg-primary" disabled={busy}>{busy ? <>{spinner}</> : <>{a.resetBtn}<ArrowRight size={17}/></>}</button>
                <div className="lg-resend">
                  {resendIn > 0 ? <span>{t.resendIn} <b>0:{String(resendIn).padStart(2, '0')}</b></span>
                    : <button type="button" className="lg-link" onClick={requestReset} disabled={busy}>{t.resend}</button>}
                </div>
              </form>
            )}
          </div>

          {screen === 'login' && <p className="lg-terms">
            {t.termsPre} {termsLinks}{AGREE_TAIL[lang] || '.'}
            <span className="lg-ver"> v{TERMS_VERSION}</span>
          </p>}
          <p className="lg-secure"><Lock size={12} aria-hidden="true"/> {t.secure}</p>
        </main>
      </div>
      <Skyline/>
    </div>
  );
}
