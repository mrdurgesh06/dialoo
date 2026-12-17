-- V54: Hindi display names for the catalogue (categories, services, subscription plans).
--
-- English columns stay the source of truth: slugs, search, Admin reports, invoices and every
-- existing client keep working unchanged. The new *_hi columns are optional; clients show them
-- only when the user has chosen Hindi and fall back to English when they are empty.
--
-- The seeded translations below are applied only where the row still carries the exact English
-- text this project seeded and no Hindi value has been entered yet, so a name that an Admin has
-- since changed is never given a mismatched Hindi label. Admins can edit every value afterwards.

ALTER TABLE categories
  ADD COLUMN name_hi VARCHAR(100) CHARACTER SET utf8mb4 NULL AFTER name,
  ADD COLUMN description_hi VARCHAR(255) CHARACTER SET utf8mb4 NULL AFTER description;

ALTER TABLE services
  ADD COLUMN name_hi VARCHAR(140) CHARACTER SET utf8mb4 NULL AFTER name,
  ADD COLUMN description_hi VARCHAR(255) CHARACTER SET utf8mb4 NULL AFTER description;

ALTER TABLE subscription_plans
  ADD COLUMN name_hi VARCHAR(60) CHARACTER SET utf8mb4 NULL AFTER name,
  ADD COLUMN features_hi VARCHAR(1000) CHARACTER SET utf8mb4 NULL AFTER features;

-- ---------- Categories ----------
UPDATE categories c JOIN (
  SELECT 'electrician' slug,'Electrician' en,'इलेक्ट्रीशियन' hi,'Wiring, fans, switches, inverter' den,'वायरिंग, पंखे, स्विच, इन्वर्टर' dhi UNION ALL
  SELECT 'plumber','Plumber','प्लंबर','Leakage, taps, pipes, bathroom fittings','लीकेज, नल, पाइप, बाथरूम फिटिंग' UNION ALL
  SELECT 'carpenter','Carpenter','बढ़ई','Furniture repair, doors, custom work','फ़र्नीचर मरम्मत, दरवाज़े, कस्टम काम' UNION ALL
  SELECT 'house-cleaning','House Cleaning','घर की सफ़ाई','Deep cleaning for home & kitchen','घर और रसोई की गहरी सफ़ाई' UNION ALL
  SELECT 'car-repair','Car Repair','कार मरम्मत','Servicing, battery, diagnostics','सर्विसिंग, बैटरी, जाँच' UNION ALL
  SELECT 'bike-repair','Bike Repair','बाइक मरम्मत','Bike servicing and quick fixes','बाइक सर्विसिंग और जल्दी मरम्मत' UNION ALL
  SELECT 'beauty-parlour','Beauty Parlour','ब्यूटी पार्लर','At-home beauty & grooming','घर पर ब्यूटी और ग्रूमिंग' UNION ALL
  SELECT 'laundry','Laundry','लॉन्ड्री','Pickup & delivery laundry','पिकअप और डिलीवरी के साथ लॉन्ड्री' UNION ALL
  SELECT 'home-maintenance','Home Maintenance','घर का रखरखाव','AC, appliance & general upkeep','AC, उपकरण और सामान्य देखभाल' UNION ALL
  SELECT 'ac-appliance-repair','AC & Appliance Repair','AC और उपकरण मरम्मत','AC, fridge, washing machine repair','AC, फ्रिज, वॉशिंग मशीन मरम्मत' UNION ALL
  SELECT 'local-shops','Local Shops','स्थानीय दुकानें','Hardware, electrical & paint shops','हार्डवेयर, बिजली और पेंट की दुकानें' UNION ALL
  SELECT 'painter','Painter','पेंटर','Home & office painting','घर और ऑफ़िस की पुताई' UNION ALL
  SELECT 'mason-labour','Mason & Labour','मिस्त्री और मज़दूर','Mistri and labour teams','मिस्त्री और मज़दूर टीमें' UNION ALL
  SELECT 'agri-equipment','Agricultural Equipment','कृषि उपकरण','Tractor, trolley, harvester access','ट्रैक्टर, ट्रॉली, हार्वेस्टर की सुविधा' UNION ALL
  SELECT 'pest-control','Pest Control','कीट नियंत्रण','Cockroach, termite, bed-bug and rodent control','कॉकरोच, दीमक, खटमल और चूहा नियंत्रण' UNION ALL
  SELECT 'ro-water-purifier','RO & Water Purifier','RO और वॉटर प्यूरीफ़ायर','RO service, filter change, new installation','RO सर्विस, फ़िल्टर बदलना, नया इंस्टॉलेशन' UNION ALL
  SELECT 'cctv-security','CCTV & Security','CCTV और सुरक्षा','CCTV, door locks, alarms and intercom','CCTV, दरवाज़े के ताले, अलार्म और इंटरकॉम' UNION ALL
  SELECT 'mobile-laptop-repair','Mobile & Laptop Repair','मोबाइल और लैपटॉप मरम्मत','Screen, battery, software and data help','स्क्रीन, बैटरी, सॉफ़्टवेयर और डेटा सहायता' UNION ALL
  SELECT 'tutor','Tutor','ट्यूटर','School & competitive exam tutors','स्कूल और प्रतियोगी परीक्षा के ट्यूटर' UNION ALL
  SELECT 'computer-networking','Computer & Networking','कंप्यूटर और नेटवर्किंग','Wi-Fi, printers, PC repair and setup','वाई-फ़ाई, प्रिंटर, PC मरम्मत और सेटअप' UNION ALL
  SELECT 'gardener','Gardener (Mali)','माली','Lawn, plants and garden care','लॉन, पौधों और बगीचे की देखभाल' UNION ALL
  SELECT 'packers-movers','Packers & Movers','पैकर्स और मूवर्स','Home and shop shifting, tempo and labour','घर और दुकान की शिफ़्टिंग, टेम्पो और मज़दूर' UNION ALL
  SELECT 'barber-mens-salon','Barber / Men''s Salon','नाई / पुरुष सैलून','Haircut, shave and grooming at home','घर पर बाल कटाई, शेव और ग्रूमिंग' UNION ALL
  SELECT 'photographer','Photographer','फ़ोटोग्राफ़र','Wedding, events, product and passport photos','शादी, कार्यक्रम, प्रोडक्ट और पासपोर्ट फ़ोटो' UNION ALL
  SELECT 'cook-chef','Cook / Chef at Home','घर पर रसोइया / शेफ़','Daily cook, party chef and tiffin help','रोज़ का रसोइया, पार्टी शेफ़ और टिफ़िन सेवा' UNION ALL
  SELECT 'driver-on-demand','Driver on Demand','ज़रूरत पर ड्राइवर','Hourly and outstation drivers','घंटे के हिसाब से और बाहर जाने के लिए ड्राइवर' UNION ALL
  SELECT 'welder-fabrication','Welder & Fabrication','वेल्डर और फ़ैब्रिकेशन','Gates, grills, sheds and steel work','गेट, ग्रिल, शेड और स्टील का काम' UNION ALL
  SELECT 'tiles-flooring','Tiles & Flooring','टाइल्स और फ़्लोरिंग','Tile, marble and floor polishing','टाइल, मार्बल और फ़र्श पॉलिश' UNION ALL
  SELECT 'waterproofing','Waterproofing','वॉटरप्रूफ़िंग','Roof, wall and bathroom leakage proofing','छत, दीवार और बाथरूम का लीकेज रोकना' UNION ALL
  SELECT 'solar-panel','Solar Panel Service','सोलर पैनल सेवा','Solar installation, cleaning and repair','सोलर इंस्टॉलेशन, सफ़ाई और मरम्मत' UNION ALL
  SELECT 'tailor','Tailor','दर्ज़ी','Stitching, alteration and boutique work','सिलाई, फ़िटिंग बदलना और बुटीक का काम' UNION ALL
  SELECT 'nurse-elder-care','Nurse & Elder Care','नर्स और बुज़ुर्ग देखभाल','Home nurse, attendant and elder care','घर पर नर्स, अटेंडेंट और बुज़ुर्गों की देखभाल' UNION ALL
  SELECT 'yoga-fitness','Yoga & Fitness Trainer','योग और फ़िटनेस ट्रेनर','Home yoga, gym and diet coaching','घर पर योग, जिम और डाइट कोचिंग' UNION ALL
  SELECT 'car-wash','Car Wash & Detailing','कार धुलाई और डिटेलिंग','Doorstep car and bike wash','घर पर कार और बाइक की धुलाई' UNION ALL
  SELECT 'tyre-shop','Tyre & Puncture','टायर और पंक्चर','Puncture, tyre change and wheel alignment','पंक्चर, टायर बदलना और व्हील अलाइनमेंट' UNION ALL
  SELECT 'glass-aluminium','Glass & Aluminium Works','काँच और एल्युमिनियम का काम','Windows, partitions, mirrors and doors','खिड़कियाँ, पार्टिशन, शीशे और दरवाज़े' UNION ALL
  SELECT 'interior-designer','Interior Designer','इंटीरियर डिज़ाइनर','Home and shop interiors','घर और दुकान का इंटीरियर' UNION ALL
  SELECT 'mehndi-artist','Mehndi Artist','मेहंदी आर्टिस्ट','Bridal and festival mehndi','दुल्हन और त्योहार की मेहंदी' UNION ALL
  SELECT 'event-tent-decor','Event Tent & Decoration','टेंट और सजावट','Tent house, flowers and stage decoration','टेंट हाउस, फूल और स्टेज सजावट' UNION ALL
  SELECT 'dj-sound','DJ & Sound','DJ और साउंड','DJ, sound and lighting for events','कार्यक्रमों के लिए DJ, साउंड और लाइटिंग' UNION ALL
  SELECT 'sofa-carpet-cleaning','Sofa & Carpet Cleaning','सोफ़ा और कालीन सफ़ाई','Shampoo and steam cleaning','शैम्पू और भाप से सफ़ाई' UNION ALL
  SELECT 'music-dance-classes','Music & Dance Classes','संगीत और नृत्य कक्षाएँ','Singing, instruments and dance teachers','गायन, वाद्य यंत्र और नृत्य शिक्षक' UNION ALL
  SELECT 'pet-care','Pet Care','पालतू पशु देखभाल','Grooming, walking, vet visits and boarding','ग्रूमिंग, घुमाना, पशु डॉक्टर और देखभाल केंद्र' UNION ALL
  SELECT 'locksmith','Locksmith','ताला-चाबी वाला','Lock opening, key making and lock change','ताला खोलना, चाबी बनाना और ताला बदलना' UNION ALL
  SELECT 'inverter-generator','Inverter & Generator Repair','इन्वर्टर और जनरेटर मरम्मत','Inverter, UPS, battery and generator repair','इन्वर्टर, UPS, बैटरी और जनरेटर मरम्मत'
) t ON t.slug=c.slug
SET c.name_hi=IF(c.name_hi IS NULL AND c.name=t.en, t.hi, c.name_hi),
    c.description_hi=IF(c.description_hi IS NULL AND c.description=t.den, t.dhi, c.description_hi);

-- ---------- Services (matched by category slug + service slug + seeded English name) ----------
UPDATE services s JOIN categories c ON c.id=s.category_id JOIN (
  SELECT 'electrician' cs,'fan-repair' slug,'Fan repair / installation' en,'पंखा मरम्मत / लगाना' hi UNION ALL
  SELECT 'electrician','switchboard','Switchboard & socket repair','स्विचबोर्ड और सॉकेट मरम्मत' UNION ALL
  SELECT 'electrician','wiring-check','House wiring check','घर की वायरिंग जाँच' UNION ALL
  SELECT 'electrician','inverter-service','Inverter / battery service','इन्वर्टर / बैटरी सर्विस' UNION ALL
  SELECT 'electrician','geyser-service','Geyser installation / repair','गीज़र लगाना / मरम्मत' UNION ALL
  SELECT 'electrician','mcb-fuse','MCB / fuse / meter fault','MCB / फ़्यूज़ / मीटर की खराबी' UNION ALL
  SELECT 'electrician','light-fitting','Light, chandelier & tube fitting','लाइट, झूमर और ट्यूब फ़िटिंग' UNION ALL
  SELECT 'electrician','doorbell-wiring','Doorbell & CCTV wiring','डोरबेल और CCTV वायरिंग' UNION ALL
  SELECT 'electrician','earthing-check','Earthing & short-circuit check','अर्थिंग और शॉर्ट-सर्किट जाँच' UNION ALL
  SELECT 'plumber','leakage-repair','Tap / pipe leakage repair','नल / पाइप लीकेज मरम्मत' UNION ALL
  SELECT 'plumber','bathroom-fitting','Bathroom fitting installation','बाथरूम फ़िटिंग लगाना' UNION ALL
  SELECT 'plumber','tank-cleaning','Water tank cleaning','पानी की टंकी की सफ़ाई' UNION ALL
  SELECT 'plumber','motor-repair','Water motor / pump repair','पानी की मोटर / पंप मरम्मत' UNION ALL
  SELECT 'plumber','drain-blockage','Drain & toilet blockage','नाली और टॉयलेट जाम' UNION ALL
  SELECT 'plumber','washbasin-install','Geyser & washbasin installation','गीज़र और वॉशबेसिन लगाना' UNION ALL
  SELECT 'plumber','tank-fitting','Borewell & overhead tank fitting','बोरवेल और छत की टंकी फ़िटिंग' UNION ALL
  SELECT 'carpenter','door-repair','Door / window repair','दरवाज़ा / खिड़की मरम्मत' UNION ALL
  SELECT 'carpenter','furniture-assembly','Furniture assembly','फ़र्नीचर जोड़ना' UNION ALL
  SELECT 'carpenter','bed-wardrobe-repair','Bed, wardrobe & sofa repair','बेड, अलमारी और सोफ़ा मरम्मत' UNION ALL
  SELECT 'carpenter','modular-kitchen','Modular kitchen work','मॉड्यूलर किचन का काम' UNION ALL
  SELECT 'carpenter','polish-varnish','Polish & varnish','पॉलिश और वार्निश' UNION ALL
  SELECT 'house-cleaning','deep-cleaning','Full home deep cleaning','पूरे घर की गहरी सफ़ाई' UNION ALL
  SELECT 'house-cleaning','kitchen-cleaning','Kitchen deep cleaning','रसोई की गहरी सफ़ाई' UNION ALL
  SELECT 'house-cleaning','bathroom-cleaning','Bathroom deep cleaning','बाथरूम की गहरी सफ़ाई' UNION ALL
  SELECT 'house-cleaning','move-cleaning','Move-in / move-out cleaning','घर बदलते समय सफ़ाई' UNION ALL
  SELECT 'house-cleaning','maid-monthly','Daily maid / part-time help (per month)','रोज़ की कामवाली / पार्ट-टाइम मदद (प्रति माह)' UNION ALL
  SELECT 'car-repair','car-service','Car general service','कार की सामान्य सर्विस' UNION ALL
  SELECT 'car-repair','car-battery','Battery jump-start / replacement','बैटरी जंप-स्टार्ट / बदलना' UNION ALL
  SELECT 'car-repair','car-ac','AC gas & cooling check','AC गैस और कूलिंग जाँच' UNION ALL
  SELECT 'car-repair','car-brake','Brake & clutch repair','ब्रेक और क्लच मरम्मत' UNION ALL
  SELECT 'car-repair','car-denting','Denting & painting','डेंटिंग और पेंटिंग' UNION ALL
  SELECT 'car-repair','car-towing','Towing / roadside help','टोइंग / सड़क पर मदद' UNION ALL
  SELECT 'bike-repair','bike-service','Bike general service','बाइक की सामान्य सर्विस' UNION ALL
  SELECT 'bike-repair','bike-puncture','Puncture repair','पंक्चर मरम्मत' UNION ALL
  SELECT 'bike-repair','bike-chain-brake','Chain, brake & clutch','चेन, ब्रेक और क्लच' UNION ALL
  SELECT 'bike-repair','bike-battery','Battery jump-start / replacement','बैटरी जंप-स्टार्ट / बदलना' UNION ALL
  SELECT 'bike-repair','bike-engine','Engine tuning','इंजन ट्यूनिंग' UNION ALL
  SELECT 'beauty-parlour','haircut-home','Haircut & styling at home','घर पर बाल कटाई और स्टाइलिंग' UNION ALL
  SELECT 'beauty-parlour','facial','Facial & cleanup','फ़ेशियल और क्लीन-अप' UNION ALL
  SELECT 'beauty-parlour','bridal-makeup','Bridal makeup','दुल्हन का मेकअप' UNION ALL
  SELECT 'beauty-parlour','waxing-threading','Waxing & threading','वैक्सिंग और थ्रेडिंग' UNION ALL
  SELECT 'beauty-parlour','hair-spa','Hair spa & colour','हेयर स्पा और कलर' UNION ALL
  SELECT 'beauty-parlour','mani-pedi','Manicure & pedicure','मैनीक्योर और पेडीक्योर' UNION ALL
  SELECT 'laundry','wash-fold','Wash & fold (per kg)','धुलाई और तह (प्रति किलो)' UNION ALL
  SELECT 'laundry','dry-cleaning','Dry cleaning (per garment)','ड्राई क्लीनिंग (प्रति कपड़ा)' UNION ALL
  SELECT 'laundry','ironing','Ironing (per piece)','इस्त्री (प्रति कपड़ा)' UNION ALL
  SELECT 'home-maintenance','handyman-visit','Home repair visit (handyman)','घर की मरम्मत विज़िट (हैंडीमैन)' UNION ALL
  SELECT 'home-maintenance','curtain-fixture','Curtain & fixture installation','पर्दे और फ़िक्सचर लगाना' UNION ALL
  SELECT 'home-maintenance','amc-enquiry','Annual maintenance (AMC) enquiry','सालाना रखरखाव (AMC) पूछताछ' UNION ALL
  SELECT 'ac-appliance-repair','ac-service','AC service (split)','AC सर्विस (स्प्लिट)' UNION ALL
  SELECT 'ac-appliance-repair','washing-machine','Washing machine repair','वॉशिंग मशीन मरम्मत' UNION ALL
  SELECT 'ac-appliance-repair','ac-install','AC installation / uninstall','AC लगाना / उतारना' UNION ALL
  SELECT 'ac-appliance-repair','fridge-repair','Refrigerator repair','फ्रिज मरम्मत' UNION ALL
  SELECT 'ac-appliance-repair','tv-microwave-repair','Microwave, TV & cooler repair','माइक्रोवेव, TV और कूलर मरम्मत' UNION ALL
  SELECT 'ac-appliance-repair','ac-gas','AC gas refill','AC गैस भरना' UNION ALL
  SELECT 'painter','room-painting','Room painting (per room)','कमरे की पुताई (प्रति कमरा)' UNION ALL
  SELECT 'painter','house-painting-sqft','Full house painting (per sq ft)','पूरे घर की पुताई (प्रति वर्ग फ़ुट)' UNION ALL
  SELECT 'painter','putty-repair','Putty & wall repair','पुट्टी और दीवार मरम्मत' UNION ALL
  SELECT 'painter','wall-texture','Wall texture & design','दीवार टेक्सचर और डिज़ाइन' UNION ALL
  SELECT 'mason-labour','mistri-day','Mistri (per day)','मिस्त्री (प्रति दिन)' UNION ALL
  SELECT 'mason-labour','labour-day','Labour helper (per day)','मज़दूर हेल्पर (प्रति दिन)' UNION ALL
  SELECT 'mason-labour','masonry-sqft','Plaster, brick & slab work (per sq ft)','प्लास्टर, ईंट और लेंटर का काम (प्रति वर्ग फ़ुट)' UNION ALL
  SELECT 'pest-control','pest-general','General pest control (cockroach, ants)','सामान्य कीट नियंत्रण (कॉकरोच, चींटियाँ)' UNION ALL
  SELECT 'pest-control','pest-termite','Termite treatment','दीमक उपचार' UNION ALL
  SELECT 'pest-control','pest-bedbug','Bed bug treatment','खटमल उपचार' UNION ALL
  SELECT 'pest-control','pest-rodent','Rodent control','चूहा नियंत्रण' UNION ALL
  SELECT 'ro-water-purifier','ro-service','RO service & filter change','RO सर्विस और फ़िल्टर बदलना' UNION ALL
  SELECT 'ro-water-purifier','ro-install','New RO installation','नया RO लगाना' UNION ALL
  SELECT 'ro-water-purifier','ro-repair','RO repair','RO मरम्मत' UNION ALL
  SELECT 'cctv-security','cctv-install','CCTV installation (per camera)','CCTV लगाना (प्रति कैमरा)' UNION ALL
  SELECT 'cctv-security','cctv-repair','CCTV repair & DVR setup','CCTV मरम्मत और DVR सेटअप' UNION ALL
  SELECT 'cctv-security','intercom','Video door phone & intercom','वीडियो डोर फ़ोन और इंटरकॉम' UNION ALL
  SELECT 'cctv-security','digital-lock','Digital lock installation','डिजिटल लॉक लगाना' UNION ALL
  SELECT 'mobile-laptop-repair','mobile-screen','Mobile screen replacement','मोबाइल स्क्रीन बदलना' UNION ALL
  SELECT 'mobile-laptop-repair','mobile-battery','Mobile battery / charging port','मोबाइल बैटरी / चार्जिंग पोर्ट' UNION ALL
  SELECT 'mobile-laptop-repair','laptop-repair','Laptop repair & OS install','लैपटॉप मरम्मत और OS इंस्टॉल' UNION ALL
  SELECT 'mobile-laptop-repair','data-recovery','Data recovery','डेटा रिकवरी' UNION ALL
  SELECT 'tutor','home-tuition','Home tuition (per month)','होम ट्यूशन (प्रति माह)' UNION ALL
  SELECT 'tutor','tutor-primary','Class 1-5 all subjects (per month)','कक्षा 1-5 सभी विषय (प्रति माह)' UNION ALL
  SELECT 'tutor','tutor-6-10','Class 6-10 maths & science (per month)','कक्षा 6-10 गणित और विज्ञान (प्रति माह)' UNION ALL
  SELECT 'tutor','tutor-11-12','Class 11-12 / board exams (per month)','कक्षा 11-12 / बोर्ड परीक्षा (प्रति माह)' UNION ALL
  SELECT 'tutor','tutor-english','Spoken English & competitive exams','स्पोकन इंग्लिश और प्रतियोगी परीक्षाएँ' UNION ALL
  SELECT 'computer-networking','wifi-setup','Wi-Fi router setup','वाई-फ़ाई राउटर सेटअप' UNION ALL
  SELECT 'computer-networking','printer-repair','Printer repair & setup','प्रिंटर मरम्मत और सेटअप' UNION ALL
  SELECT 'computer-networking','desktop-repair','Desktop assembly & repair','डेस्कटॉप जोड़ना और मरम्मत' UNION ALL
  SELECT 'computer-networking','lan-wiring','Office network & LAN wiring','ऑफ़िस नेटवर्क और LAN वायरिंग' UNION ALL
  SELECT 'gardener','garden-visit','Garden maintenance (visit)','बगीचे का रखरखाव (विज़िट)' UNION ALL
  SELECT 'gardener','lawn-monthly','Lawn cutting & plant care (monthly)','घास कटाई और पौधों की देखभाल (मासिक)' UNION ALL
  SELECT 'gardener','terrace-garden','Terrace / kitchen garden setup','छत / किचन गार्डन तैयार करना' UNION ALL
  SELECT 'packers-movers','shift-1bhk','1 BHK shifting (local)','1 BHK शिफ़्टिंग (स्थानीय)' UNION ALL
  SELECT 'packers-movers','shift-3bhk','2-3 BHK shifting (local)','2-3 BHK शिफ़्टिंग (स्थानीय)' UNION ALL
  SELECT 'packers-movers','tempo-labour','Tempo / mini truck with labour','मज़दूरों के साथ टेम्पो / छोटा ट्रक' UNION ALL
  SELECT 'packers-movers','shift-office','Shop / office shifting','दुकान / ऑफ़िस शिफ़्टिंग' UNION ALL
  SELECT 'barber-mens-salon','barber-haircut','Haircut at home','घर पर बाल कटाई' UNION ALL
  SELECT 'barber-mens-salon','barber-hair-beard','Haircut + beard','बाल कटाई + दाढ़ी' UNION ALL
  SELECT 'barber-mens-salon','barber-facial','Facial & head massage','फ़ेशियल और सिर की मालिश' UNION ALL
  SELECT 'photographer','wedding-photo','Wedding photography (per day)','शादी की फ़ोटोग्राफ़ी (प्रति दिन)' UNION ALL
  SELECT 'photographer','event-photo','Event / birthday photography','कार्यक्रम / जन्मदिन फ़ोटोग्राफ़ी' UNION ALL
  SELECT 'photographer','product-photo','Product / shop photoshoot','प्रोडक्ट / दुकान फ़ोटोशूट' UNION ALL
  SELECT 'photographer','passport-photo','Passport size photos at home','घर पर पासपोर्ट साइज़ फ़ोटो' UNION ALL
  SELECT 'cook-chef','cook-monthly','Daily cook (per month)','रोज़ का रसोइया (प्रति माह)' UNION ALL
  SELECT 'cook-chef','party-chef','Party chef (per event)','पार्टी शेफ़ (प्रति कार्यक्रम)' UNION ALL
  SELECT 'cook-chef','tiffin-monthly','Tiffin service (per month)','टिफ़िन सेवा (प्रति माह)' UNION ALL
  SELECT 'driver-on-demand','driver-day','Driver per day (8 hours)','ड्राइवर प्रति दिन (8 घंटे)' UNION ALL
  SELECT 'driver-on-demand','driver-outstation','Outstation driver (per day)','बाहर जाने के लिए ड्राइवर (प्रति दिन)' UNION ALL
  SELECT 'driver-on-demand','driver-monthly','Monthly driver','मासिक ड्राइवर' UNION ALL
  SELECT 'welder-fabrication','gate-grill','Gate & grill work (per kg)','गेट और ग्रिल का काम (प्रति किलो)' UNION ALL
  SELECT 'welder-fabrication','shed-structure','Shed & roof structure','शेड और छत का ढाँचा' UNION ALL
  SELECT 'welder-fabrication','welding-repair','Welding repair visit','वेल्डिंग मरम्मत विज़िट' UNION ALL
  SELECT 'tiles-flooring','tile-laying','Floor tile laying (per sq ft)','फ़र्श टाइल लगाना (प्रति वर्ग फ़ुट)' UNION ALL
  SELECT 'tiles-flooring','marble-polish','Marble & granite polishing','मार्बल और ग्रेनाइट पॉलिश' UNION ALL
  SELECT 'tiles-flooring','tile-repair','Tile repair / grouting','टाइल मरम्मत / ग्राउटिंग' UNION ALL
  SELECT 'waterproofing','roof-waterproof','Roof waterproofing (per sq ft)','छत वॉटरप्रूफ़िंग (प्रति वर्ग फ़ुट)' UNION ALL
  SELECT 'waterproofing','bathroom-waterproof','Bathroom leakage proofing','बाथरूम लीकेज रोकना' UNION ALL
  SELECT 'waterproofing','wall-seepage','Wall seepage treatment','दीवार की सीलन का उपचार' UNION ALL
  SELECT 'solar-panel','solar-clean','Solar panel cleaning','सोलर पैनल सफ़ाई' UNION ALL
  SELECT 'solar-panel','solar-install','Solar system installation enquiry','सोलर सिस्टम लगाने की पूछताछ' UNION ALL
  SELECT 'solar-panel','solar-repair','Solar inverter / battery repair','सोलर इन्वर्टर / बैटरी मरम्मत' UNION ALL
  SELECT 'tailor','tailor-stitch','Blouse / suit stitching','ब्लाउज़ / सूट सिलाई' UNION ALL
  SELECT 'tailor','tailor-alter','Alteration','फ़िटिंग बदलना' UNION ALL
  SELECT 'tailor','tailor-shirt','Shirt / trouser stitching','शर्ट / पैंट सिलाई' UNION ALL
  SELECT 'nurse-elder-care','nurse-12h','Home nurse (12 hours)','घर पर नर्स (12 घंटे)' UNION ALL
  SELECT 'nurse-elder-care','attendant-24h','Elder care attendant (24 hours)','बुज़ुर्ग देखभाल अटेंडेंट (24 घंटे)' UNION ALL
  SELECT 'nurse-elder-care','nurse-injection','Injection / dressing at home','घर पर इंजेक्शन / पट्टी' UNION ALL
  SELECT 'yoga-fitness','yoga-monthly','Home yoga class (per month)','घर पर योग कक्षा (प्रति माह)' UNION ALL
  SELECT 'yoga-fitness','fitness-monthly','Personal fitness trainer (per month)','पर्सनल फ़िटनेस ट्रेनर (प्रति माह)' UNION ALL
  SELECT 'yoga-fitness','diet-plan','Diet & weight-loss plan','डाइट और वज़न घटाने का प्लान' UNION ALL
  SELECT 'car-wash','car-wash-basic','Car wash at doorstep','घर पर कार धुलाई' UNION ALL
  SELECT 'car-wash','car-interior','Car interior deep cleaning','कार के अंदर की गहरी सफ़ाई' UNION ALL
  SELECT 'car-wash','bike-wash','Bike wash','बाइक धुलाई' UNION ALL
  SELECT 'car-wash','car-polish','Polish & ceramic coating enquiry','पॉलिश और सिरेमिक कोटिंग पूछताछ' UNION ALL
  SELECT 'tyre-shop','tyre-puncture','Puncture repair','पंक्चर मरम्मत' UNION ALL
  SELECT 'tyre-shop','tyre-change','Tyre change','टायर बदलना' UNION ALL
  SELECT 'tyre-shop','wheel-align','Wheel balancing & alignment','व्हील बैलेंसिंग और अलाइनमेंट' UNION ALL
  SELECT 'glass-aluminium','aluminium-window','Aluminium window / door','एल्युमिनियम खिड़की / दरवाज़ा' UNION ALL
  SELECT 'glass-aluminium','glass-partition','Glass partition & mirror','काँच पार्टिशन और शीशा' UNION ALL
  SELECT 'glass-aluminium','glass-repair','Glass repair visit','काँच मरम्मत विज़िट' UNION ALL
  SELECT 'interior-designer','interior-consult','Design consultation','डिज़ाइन परामर्श' UNION ALL
  SELECT 'interior-designer','interior-full','Full home interior (enquiry)','पूरे घर का इंटीरियर (पूछताछ)' UNION ALL
  SELECT 'interior-designer','false-ceiling','False ceiling work','फ़ॉल्स सीलिंग का काम' UNION ALL
  SELECT 'mehndi-artist','mehndi-bridal','Bridal mehndi','दुल्हन की मेहंदी' UNION ALL
  SELECT 'mehndi-artist','mehndi-party','Festival / party mehndi','त्योहार / पार्टी मेहंदी' UNION ALL
  SELECT 'event-tent-decor','tent-chairs','Tent & chairs (per day)','टेंट और कुर्सियाँ (प्रति दिन)' UNION ALL
  SELECT 'event-tent-decor','stage-decor','Flower & stage decoration','फूल और स्टेज सजावट' UNION ALL
  SELECT 'event-tent-decor','birthday-decor','Birthday / baby shower decoration','जन्मदिन / गोद भराई सजावट' UNION ALL
  SELECT 'dj-sound','dj-event','DJ with sound (per event)','साउंड के साथ DJ (प्रति कार्यक्रम)' UNION ALL
  SELECT 'dj-sound','sound-lights','Sound & lights only','सिर्फ़ साउंड और लाइट' UNION ALL
  SELECT 'dj-sound','band-dhol','Band baja / dhol','बैंड बाजा / ढोल' UNION ALL
  SELECT 'sofa-carpet-cleaning','sofa-shampoo','Sofa shampoo (per seat)','सोफ़ा शैम्पू (प्रति सीट)' UNION ALL
  SELECT 'sofa-carpet-cleaning','carpet-steam','Carpet steam cleaning','कालीन की भाप से सफ़ाई' UNION ALL
  SELECT 'sofa-carpet-cleaning','mattress-clean','Mattress cleaning','गद्दे की सफ़ाई' UNION ALL
  SELECT 'music-dance-classes','music-vocal','Singing / harmonium (per month)','गायन / हारमोनियम (प्रति माह)' UNION ALL
  SELECT 'music-dance-classes','music-instrument','Guitar / keyboard (per month)','गिटार / कीबोर्ड (प्रति माह)' UNION ALL
  SELECT 'music-dance-classes','dance-class','Dance class (per month)','नृत्य कक्षा (प्रति माह)' UNION ALL
  SELECT 'pet-care','pet-grooming','Pet grooming at home','घर पर पालतू की ग्रूमिंग' UNION ALL
  SELECT 'pet-care','dog-walking','Dog walking (per month)','कुत्ते को घुमाना (प्रति माह)' UNION ALL
  SELECT 'pet-care','vet-visit','Vet visit at home','घर पर पशु डॉक्टर' UNION ALL
  SELECT 'locksmith','lock-open','Lock opening','ताला खोलना' UNION ALL
  SELECT 'locksmith','key-duplicate','Duplicate key making','डुप्लिकेट चाबी बनाना' UNION ALL
  SELECT 'locksmith','lock-change','Lock change / new lock fitting','ताला बदलना / नया ताला लगाना' UNION ALL
  SELECT 'inverter-generator','inverter-repair','Inverter / UPS repair','इन्वर्टर / UPS मरम्मत' UNION ALL
  SELECT 'inverter-generator','battery-fitting','New battery fitting','नई बैटरी लगाना' UNION ALL
  SELECT 'inverter-generator','generator-service','Generator servicing','जनरेटर सर्विसिंग'
) t ON t.cs=c.slug AND t.slug=s.slug
SET s.name_hi=t.hi
WHERE s.name_hi IS NULL AND s.name=t.en;

-- ---------- Subscription plans (FREE revenue mode is unchanged: prices and active flags are not touched) ----------
UPDATE subscription_plans p JOIN (
  SELECT 'Free' en,'निःशुल्क' hi,'Free trial listing: basic profile, up to 5 booking requests' fen,'निःशुल्क ट्रायल लिस्टिंग: बेसिक प्रोफ़ाइल, अधिकतम 5 बुकिंग अनुरोध' fhi UNION ALL
  SELECT 'Dialoo Provider','Dialoo पार्टनर','Verified listing, priority in search, unlimited booking requests, chat and call, provider dashboard','सत्यापित लिस्टिंग, खोज में प्राथमिकता, असीमित बुकिंग अनुरोध, चैट और कॉल, पार्टनर डैशबोर्ड' UNION ALL
  SELECT 'Pro','प्रो','Priority placement, analytics','प्राथमिक स्थान, विश्लेषण' UNION ALL
  SELECT 'Business','बिज़नेस','Multi-employee business profile features','कई कर्मचारियों वाली बिज़नेस प्रोफ़ाइल सुविधाएँ'
) t ON t.en=p.name
SET p.name_hi=IF(p.name_hi IS NULL, t.hi, p.name_hi),
    p.features_hi=IF(p.features_hi IS NULL AND p.features=t.fen, t.fhi, p.features_hi);
