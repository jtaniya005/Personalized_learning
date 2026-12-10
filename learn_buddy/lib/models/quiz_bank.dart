import 'dart:math';
import 'mock_data.dart';

/// Instant local Board-Exam MCQ bank for Class 10 & Class 12 (all major subjects).
/// Loads in 0ms with shuffled questions & difficulty tagging so students never wait on network/LLM.
class QuizBank {
  QuizBank._();

  static List<QuizQuestion> getQuestions({
    required int studentClass,
    required String subject,
    String difficulty = 'medium',
    int count = 5,
  }) {
    final normalized = _normalizeSubjectKey(subject);
    final classMap = studentClass == 12 ? _class12Bank : _class10Bank;

    List<QuizQuestion>? pool = classMap[normalized];
    // Cross-class fallback if a subject exists in the other bank
    pool ??= (studentClass == 12 ? _class10Bank : _class12Bank)[normalized];
    // General board aptitude fallback for custom regional/state subjects
    pool ??= _generalBoardFallback(studentClass, subject);

    final shuffled = List<QuizQuestion>.from(pool)..shuffle(Random());
    final picked = shuffled.take(count.clamp(1, shuffled.length)).toList();

    // Re-index cleanly and apply requested difficulty badge
    return List.generate(picked.length, (i) {
      final q = picked[i];
      return QuizQuestion(
        id: i + 1,
        question: q.question,
        options: q.options,
        correctIndex: q.correctIndex,
        explanation: q.explanation,
        difficulty: difficulty,
      );
    });
  }

  static String _normalizeSubjectKey(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('math')) return 'mathematics';
    if (s.contains('social') || s == 'sst') return 'social science';
    if (s.contains('phys')) return 'physics';
    if (s.contains('chem')) return 'chemistry';
    if (s.contains('bio')) return 'biology';
    if (s.contains('computer') || s.contains('informatics') || s == 'cs') {
      return 'computer science';
    }
    if (s.contains('information tech') || s == 'it') return 'information technology';
    if (s.contains('science')) return 'science';
    if (s.contains('eng')) return 'english';
    if (s.contains('hindi')) return 'hindi';
    if (s.contains('account')) return 'accountancy';
    if (s.contains('business')) return 'business studies';
    if (s.contains('econ')) return 'economics';
    if (s.contains('hist')) return 'history';
    if (s.contains('polit') || s.contains('civic')) return 'political science';
    if (s.contains('geog')) return 'geography';
    return s;
  }

  // ══════════════════════════════════════════════════════════════
  // CLASS 10 SUBJECT BANKS (NCERT / CBSE / STATE BOARD)
  // ══════════════════════════════════════════════════════════════
  static const Map<String, List<QuizQuestion>> _class10Bank = {
    'mathematics': [
      QuizQuestion(
        id: 1,
        question: 'If the discriminant D = b² - 4ac of a quadratic equation ax² + bx + c = 0 is zero, then the equation has:',
        options: [
          'Two distinct real roots',
          'Two equal real roots',
          'No real roots',
          'Infinitely many roots',
        ],
        correctIndex: 1,
        explanation: 'When D = b² - 4ac = 0, both roots equal -b / (2a), giving two real and equal roots.',
      ),
      QuizQuestion(
        id: 2,
        question: 'What is the value of sin² 30° + cos² 30°?',
        options: ['0', '1/2', '1', '√3/2'],
        correctIndex: 2,
        explanation: 'By the fundamental trigonometric identity, sin² θ + cos² θ = 1 for any angle θ.',
      ),
      QuizQuestion(
        id: 3,
        question: 'The HCF of 96 and 404 by prime factorisation is:',
        options: ['2', '4', '8', '16'],
        correctIndex: 1,
        explanation: '96 = 2⁵ × 3 and 404 = 2² × 101, so HCF = 2² = 4.',
      ),
      QuizQuestion(
        id: 4,
        question: 'In an Arithmetic Progression (AP), if a = 7 and d = 3, what is the 8th term (a₈)?',
        options: ['25', '28', '31', '24'],
        correctIndex: 1,
        explanation: 'Using aₙ = a + (n - 1)d: a₈ = 7 + (8 - 1)×3 = 7 + 21 = 28.',
      ),
      QuizQuestion(
        id: 5,
        question: 'The distance of the point P(-6, 8) from the origin (0, 0) is:',
        options: ['8 units', '10 units', '14 units', '6 units'],
        correctIndex: 1,
        explanation: 'Distance = √((-6)² + 8²) = √(36 + 64) = √100 = 10 units.',
      ),
      QuizQuestion(
        id: 6,
        question: 'A die is thrown once. What is the probability of getting a prime number?',
        options: ['1/6', '1/3', '1/2', '2/3'],
        correctIndex: 2,
        explanation: 'Prime numbers on a die are {2, 3, 5} (3 out of 6 outcomes), so P = 3/6 = 1/2.',
      ),
    ],
    'science': [
      QuizQuestion(
        id: 1,
        question: 'Which gas is evolved when dilute hydrochloric acid reacts with zinc granules?',
        options: ['Oxygen', 'Carbon dioxide', 'Hydrogen', 'Chlorine'],
        correctIndex: 2,
        explanation: 'Zn + 2HCl → ZnCl₂ + H₂↑. Active metals displace hydrogen gas from dilute acids.',
      ),
      QuizQuestion(
        id: 2,
        question: 'What is the SI unit of electrical resistance?',
        options: ['Volt (V)', 'Ampere (A)', 'Ohm (Ω)', 'Watt (W)'],
        correctIndex: 2,
        explanation: 'By Ohm\'s Law R = V / I, the SI unit of resistance is Ohm (Ω).',
      ),
      QuizQuestion(
        id: 3,
        question: 'Which part of the human brain is responsible for maintaining posture and balance?',
        options: ['Cerebrum', 'Cerebellum', 'Medulla', 'Pons'],
        correctIndex: 1,
        explanation: 'The cerebellum (hindbrain) controls precision of voluntary actions, posture, and balance.',
      ),
      QuizQuestion(
        id: 4,
        question: 'The focal length of a convex lens is +50 cm. What is its power?',
        options: ['+2 D', '-2 D', '+0.5 D', '+5 D'],
        correctIndex: 0,
        explanation: 'Power P = 1 / f(in metres) = 1 / 0.5 = +2 Dioptres (+2 D).',
      ),
      QuizQuestion(
        id: 5,
        question: 'What is the pH value of pure neutral water at 25°C?',
        options: ['0', '5', '7', '14'],
        correctIndex: 2,
        explanation: 'Pure water has equal H⁺ and OH⁻ concentrations, giving a neutral pH of 7.',
      ),
      QuizQuestion(
        id: 6,
        question: 'The functional unit of the human kidney is called:',
        options: ['Neuron', 'Nephron', 'Alveolus', 'Villus'],
        correctIndex: 1,
        explanation: 'Each kidney contains millions of filtration units called nephrons that form urine.',
      ),
    ],
    'social science': [
      QuizQuestion(
        id: 1,
        question: 'Who led the famous Salt March (Dandi March) in March 1930?',
        options: ['Subhas Chandra Bose', 'Mahatma Gandhi', 'Jawaharlal Nehru', 'Sardar Patel'],
        correctIndex: 1,
        explanation: 'Mahatma Gandhi led the 240-mile Dandi March from Sabarmati Ashram to launch Civil Disobedience.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Black soil (Regur soil) is most suitable for cultivating which crop?',
        options: ['Tea', 'Cotton', 'Jute', 'Apple'],
        correctIndex: 1,
        explanation: 'Black soil retains moisture well and is rich in calcium and magnesium, ideal for cotton.',
      ),
      QuizQuestion(
        id: 3,
        question: 'In a federal system like India, power is divided between:',
        options: [
          'Central authority and constituent state units',
          'Military and Judiciary only',
          'Two political parties only',
          'Private companies and NGOs',
        ],
        correctIndex: 0,
        explanation: 'Federalism constitutionally divides power between the Union (Centre) and State governments.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which sector of the Indian economy is also known as the Service Sector?',
        options: ['Primary sector', 'Secondary sector', 'Tertiary sector', 'Quaternary sector'],
        correctIndex: 2,
        explanation: 'The Tertiary sector provides services like banking, transport, IT, education, and healthcare.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which institution supervises formal sources of credit in India?',
        options: ['SEBI', 'Reserve Bank of India (RBI)', 'NITI Aayog', 'Election Commission'],
        correctIndex: 1,
        explanation: 'The RBI monitors banks\' cash balances and ensures credit reaches small borrowers too.',
      ),
      QuizQuestion(
        id: 6,
        question: 'The Treaty of Vienna (1815) was hosted by which Austrian Chancellor?',
        options: ['Otto von Bismarck', 'Duke Metternich', 'Giuseppe Mazzini', 'Napoleon Bonaparte'],
        correctIndex: 1,
        explanation: 'Duke Metternich hosted the Congress of Vienna in 1815 to restore conservative monarchies in Europe.',
      ),
    ],
    'english': [
      QuizQuestion(
        id: 1,
        question: 'Choose the correct reported speech: He said, "I am studying for my boards."',
        options: [
          'He said that he is studying for his boards.',
          'He said that he was studying for his boards.',
          'He told that I was studying for my boards.',
          'He said he studied for his boards.',
        ],
        correctIndex: 1,
        explanation: 'Present continuous ("am studying") shifts to past continuous ("was studying") in indirect speech.',
      ),
      QuizQuestion(
        id: 2,
        question: 'In "A Letter to God", what did Lencho compare the large raindrops to?',
        options: ['Silver pearls', 'Ten-cent coins', 'Diamonds', 'Crystals'],
        correctIndex: 1,
        explanation: 'Lencho called big drops ten-cent pieces and little ones five-cent pieces because rain meant harvest income.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Identify the poetic device in: "The fog comes on little cat feet."',
        options: ['Simile', 'Metaphor', 'Oxymoron', 'Alliteration'],
        correctIndex: 1,
        explanation: 'Carl Sandburg directly equates fog to a silent cat without using "like" or "as" — an extended metaphor.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Fill in the blank with the correct subject-verb agreement: "Neither the teacher nor the students ___ present."',
        options: ['was', 'is', 'were', 'has been'],
        correctIndex: 2,
        explanation: 'With "neither...nor", the verb agrees with the nearer subject ("students" → plural → "were").',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which modal verb expresses a strong moral obligation?',
        options: ['might', 'ought to', 'could', 'may'],
        correctIndex: 1,
        explanation: '"Ought to" (and "must") conveys moral duty or strong obligation.',
      ),
      QuizQuestion(
        id: 6,
        question: 'In Nelson Mandela\'s "Long Walk to Freedom", what does courage mean to him?',
        options: [
          'Complete absence of fear',
          'Triumph over fear',
          'Ignoring all dangers',
          'Fighting alone',
        ],
        correctIndex: 1,
        explanation: 'Mandela states that courage is not the absence of fear, but the triumph over it.',
      ),
    ],
    'hindi': [
      QuizQuestion(
        id: 1,
        question: '"नीलकंठ" शब्द में कौन-सा समास है?',
        options: ['द्वंद्व समास', 'बहुव्रीहि समास', 'अव्ययीभाव समास', 'दिगु समास'],
        correctIndex: 1,
        explanation: 'नीला है कंठ जिसका अर्थात् शिव — जब तीसरा अर्थ प्रधान हो तो बहुव्रीहि समास होता है।',
      ),
      QuizQuestion(
        id: 2,
        question: '"रचना के आधार पर" वाक्य के कितने भेद होते हैं?',
        options: ['दो', 'तीन', 'चार', 'पाँच'],
        correctIndex: 1,
        explanation: 'रचना के आधार पर वाक्य के तीन भेद होते हैं: सरल वाक्य, संयुक्त वाक्य और मिश्र वाक्य।',
      ),
      QuizQuestion(
        id: 3,
        question: '"सूरदास के पद" में गोपियों ने उद्धव के योग-संदेश की तुलना किससे की है?',
        options: ['मीठे फल से', 'कड़वी ककड़ी से', 'कमल के पत्ते से', 'शीतल जल से'],
        correctIndex: 1,
        explanation: 'गोपियों ने उद्धव के योग संदेश को "कड़वी ककड़ी" के समान अरुचिकर बताया।',
      ),
      QuizQuestion(
        id: 4,
        question: '"नौ दो ग्यारह होना" मुहावरे का सही अर्थ क्या है?',
        options: ['जोड़ लगाना', 'भाग जाना', 'एकत्र होना', 'हार मानना'],
        correctIndex: 1,
        explanation: '"नौ दो ग्यारह होना" का अर्थ तुरंत भाग जाना या गायब हो जाना है।',
      ),
      QuizQuestion(
        id: 5,
        question: '"मुझसे चला नहीं जाता" — यह वाक्य किस वाच्य का उदाहरण है?',
        options: ['कर्तृवाच्य', 'कर्मवाच्य', 'भाववाच्य', 'मिश्र वाच्य'],
        correctIndex: 2,
        explanation: 'जहाँ क्रिया अकर्मक हो और असमर्थता/भाव की प्रधानता हो, वहाँ भाववाच्य होता है।',
      ),
      QuizQuestion(
        id: 6,
        question: '"नेताजी का चश्मा" पाठ के लेखक कौन हैं?',
        options: ['रामवृक्ष बेनीपुरी', 'स्वयं प्रकाश', 'यशपाल', 'मन्नू भंडारी'],
        correctIndex: 1,
        explanation: '"नेताजी का चश्मा" प्रसिद्ध कथाकार स्वयं प्रकाश द्वारा रचित कहानी है।',
      ),
    ],
    'computer science': [
      QuizQuestion(
        id: 1,
        question: 'Which HTML tag is used to create a hyperlink to another webpage?',
        options: ['<link>', '<a>', '<href>', '<url>'],
        correctIndex: 1,
        explanation: 'The anchor tag <a href="URL"> creates clickable hyperlinks in HTML.',
      ),
      QuizQuestion(
        id: 2,
        question: 'What does HTTP stand for in web networking?',
        options: [
          'Hyper Text Transfer Protocol',
          'High Tech Transmission Program',
          'Hyperlink Text Tracking Process',
          'Host Transfer Text Protocol',
        ],
        correctIndex: 0,
        explanation: 'HTTP (Hyper Text Transfer Protocol) governs communication between web browsers and servers.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Which CSS property changes the text color of an HTML element?',
        options: ['font-color', 'text-style', 'color', 'foreground'],
        correctIndex: 2,
        explanation: 'In CSS, the "color" property sets the foreground text color of an element.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which of the following is an example of a strong cybersecurity practice?',
        options: [
          'Sharing OTPs with friends',
          'Using the same password everywhere',
          'Enabling Two-Factor Authentication (2FA)',
          'Clicking unknown email attachments',
        ],
        correctIndex: 2,
        explanation: 'Two-Factor Authentication adds a second verification layer beyond passwords.',
      ),
      QuizQuestion(
        id: 5,
        question: 'In HTML tables, which tag defines a table row?',
        options: ['<td>', '<th>', '<tr>', '<row>'],
        correctIndex: 2,
        explanation: '<tr> defines a table row, while <th> defines header cells and <td> defines data cells.',
      ),
    ],
    'information technology': [
      QuizQuestion(
        id: 1,
        question: 'In a Relational Database (RDBMS), a field that uniquely identifies each record in a table is called:',
        options: ['Foreign Key', 'Primary Key', 'Duplicate Key', 'Composite Row'],
        correctIndex: 1,
        explanation: 'A Primary Key uniquely identifies every row and cannot contain NULL or duplicate values.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which SQL command is used to retrieve data from a database table?',
        options: ['INSERT', 'UPDATE', 'SELECT', 'DELETE'],
        correctIndex: 2,
        explanation: 'The SELECT statement queries and fetches specific rows and columns from tables.',
      ),
      QuizQuestion(
        id: 3,
        question: 'In a Spreadsheet, every formula must begin with which symbol?',
        options: ['#', '@', '=', '\$'],
        correctIndex: 2,
        explanation: 'Spreadsheet formulas always start with an equals sign (=), e.g., =SUM(A1:A5).',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which feature in a word processor lets you send personalized letters to many recipients at once?',
        options: ['Macro', 'Mail Merge', 'Header & Footer', 'Track Changes'],
        correctIndex: 1,
        explanation: 'Mail Merge combines a main document template with a recipient data source automatically.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which shortcut key is commonly used to save a document?',
        options: ['Ctrl + P', 'Ctrl + S', 'Ctrl + X', 'Ctrl + Z'],
        correctIndex: 1,
        explanation: 'Ctrl + S saves the current document quickly in almost all office suites.',
      ),
    ],
  };

  // ══════════════════════════════════════════════════════════════
  // CLASS 12 SUBJECT BANKS (PCM / PCB / COMMERCE / HUMANITIES)
  // ══════════════════════════════════════════════════════════════
  static const Map<String, List<QuizQuestion>> _class12Bank = {
    'physics': [
      QuizQuestion(
        id: 1,
        question: 'According to Gauss\'s Law, the total electric flux through a closed surface enclosing charge q is:',
        options: ['q · ε₀', 'q / ε₀', 'ε₀ / q', 'q / (4πε₀)'],
        correctIndex: 1,
        explanation: 'Gauss\'s Law states Φ = ∮ E · dA = q_enclosed / ε₀.',
      ),
      QuizQuestion(
        id: 2,
        question: 'What is the SI unit of magnetic flux?',
        options: ['Tesla (T)', 'Weber (Wb)', 'Henry (H)', 'Farad (F)'],
        correctIndex: 1,
        explanation: 'Magnetic flux Φ = B · A has SI unit Weber (Wb) = Tesla · m².',
      ),
      QuizQuestion(
        id: 3,
        question: 'In Young\'s Double Slit Experiment, if the distance between the slits is halved, the fringe width β becomes:',
        options: ['Half', 'Double', 'Four times', 'Unchanged'],
        correctIndex: 1,
        explanation: 'Fringe width β = λD / d. Halving slit separation d doubles β.',
      ),
      QuizQuestion(
        id: 4,
        question: 'In a p-n junction diode under forward bias, the width of the depletion layer:',
        options: ['Increases', 'Decreases', 'Becomes infinite', 'Remains constant'],
        correctIndex: 1,
        explanation: 'Forward bias opposes the built-in barrier potential, reducing the depletion layer width.',
      ),
      QuizQuestion(
        id: 5,
        question: 'According to Einstein\'s photoelectric equation, the maximum kinetic energy of emitted photoelectrons depends on:',
        options: [
          'Intensity of incident light only',
          'Frequency of incident light and work function',
          'Area of the metal plate',
          'Time of exposure',
        ],
        correctIndex: 1,
        explanation: 'K_max = hν - φ₀; it increases linearly with frequency ν above threshold frequency ν₀.',
      ),
      QuizQuestion(
        id: 6,
        question: 'Lenz\'s Law is a direct consequence of the law of conservation of:',
        options: ['Charge', 'Linear momentum', 'Energy', 'Angular momentum'],
        correctIndex: 2,
        explanation: 'Induced EMF always opposes its cause so mechanical work converts into electrical energy, conserving energy.',
      ),
    ],
    'chemistry': [
      QuizQuestion(
        id: 1,
        question: 'Which of the following is a colligative property of a dilute solution?',
        options: ['Surface tension', 'Viscosity', 'Osmotic pressure', 'Refractive index'],
        correctIndex: 2,
        explanation: 'Colligative properties (RLVP, ΔTb, ΔTf, Osmotic Pressure π) depend only on solute particle count.',
      ),
      QuizQuestion(
        id: 2,
        question: 'For a first-order reaction, the half-life t₁/₂ is:',
        options: [
          'Directly proportional to initial concentration',
          'Independent of initial concentration',
          'Inversely proportional to initial concentration',
          'Zero at equilibrium',
        ],
        correctIndex: 1,
        explanation: 'For a first-order reaction, t₁/₂ = 0.693 / k, which does not depend on [R]₀.',
      ),
      QuizQuestion(
        id: 3,
        question: 'What is the oxidation state of Iron (Fe) in K₄[Fe(CN)₆]?',
        options: ['+2', '+3', '+4', '0'],
        correctIndex: 0,
        explanation: '4(+1) + x + 6(-1) = 0 ⇒ x = +2.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which reagent distinguishes aldehydes from ketones by forming a silver mirror?',
        options: ['Lucas reagent', 'Tollen\'s reagent', 'Grignard reagent', 'Hinsberg reagent'],
        correctIndex: 1,
        explanation: 'Tollen\'s reagent (ammoniacal AgNO₃) is reduced by aldehydes to metallic silver (silver mirror test).',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which nitrogenous base is present in RNA but NOT in DNA?',
        options: ['Adenine', 'Guanine', 'Uracil', 'Cytosine'],
        correctIndex: 2,
        explanation: 'RNA contains Uracil (U) in place of Thymine (T) found in DNA.',
      ),
      QuizQuestion(
        id: 6,
        question: 'The SN1 reaction mechanism proceeds via the formation of which intermediate?',
        options: ['Carbanion', 'Carbocation', 'Free radical', 'Carbene'],
        correctIndex: 1,
        explanation: 'SN1 is a two-step unimolecular substitution whose rate-determining step forms a planar carbocation.',
      ),
    ],
    'mathematics': [
      QuizQuestion(
        id: 1,
        question: 'What is the derivative of sin(x²) with respect to x?',
        options: ['cos(x²)', '2x cos(x²)', '-2x cos(x²)', 'x² cos(x)'],
        correctIndex: 1,
        explanation: 'By the Chain Rule: d/dx [sin(x²)] = cos(x²) · d/dx(x²) = 2x cos(x²).',
      ),
      QuizQuestion(
        id: 2,
        question: 'If A is a square matrix of order 3 and |A| = 5, then what is |2A|?',
        options: ['10', '20', '40', '80'],
        correctIndex: 2,
        explanation: 'For an n × n matrix, |kA| = kⁿ|A|. Here |2A| = 2³ × 5 = 8 × 5 = 40.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Evaluate the integral ∫ (1 / x) dx:',
        options: ['x² / 2 + C', 'log|x| + C', '-1 / x² + C', 'eˣ + C'],
        correctIndex: 1,
        explanation: 'Since d/dx (log|x|) = 1/x, the antiderivative ∫ (1/x) dx = log|x| + C.',
      ),
      QuizQuestion(
        id: 4,
        question: 'If two non-zero vectors a and b are perpendicular, then their dot product a · b equals:',
        options: ['1', '-1', '0', '|a||b|'],
        correctIndex: 2,
        explanation: 'a · b = |a||b| cos 90° = 0 for perpendicular vectors.',
      ),
      QuizQuestion(
        id: 5,
        question: 'What is the principal value of sin⁻¹(1/2)?',
        options: ['π / 6', 'π / 4', 'π / 3', 'π / 2'],
        correctIndex: 0,
        explanation: 'sin(π/6) = 1/2 and π/6 lies in the principal branch [-π/2, π/2].',
      ),
      QuizQuestion(
        id: 6,
        question: 'If P(A) = 0.6, P(B) = 0.5 and A, B are independent events, what is P(A ∩ B)?',
        options: ['0.11', '0.30', '0.80', '1.10'],
        correctIndex: 1,
        explanation: 'For independent events, P(A ∩ B) = P(A) × P(B) = 0.6 × 0.5 = 0.30.',
      ),
    ],
    'biology': [
      QuizQuestion(
        id: 1,
        question: 'Which enzyme synthesizes the new DNA strand during DNA replication?',
        options: ['RNA Polymerase', 'DNA Polymerase', 'Ligase', 'Restriction Endonuclease'],
        correctIndex: 1,
        explanation: 'DNA-dependent DNA polymerase catalyses polymerization of deoxynucleotides in the 5\'→3\' direction.',
      ),
      QuizQuestion(
        id: 2,
        question: 'In angiosperms, double fertilisation produces a diploid zygote and a:',
        options: [
          'Haploid endosperm',
          'Triploid Primary Endosperm Nucleus (PEN)',
          'Diploid polar nucleus',
          'Tetraploid embryo',
        ],
        correctIndex: 1,
        explanation: 'Triple fusion of one male gamete (n) with two polar nuclei (n + n) forms the triploid (3n) PEN.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Restriction enzymes used in recombinant DNA technology are popularly called:',
        options: ['Molecular glue', 'Molecular scissors', 'Cloning vectors', 'Ribozymes'],
        correctIndex: 1,
        explanation: 'Restriction endonucleases recognize specific palindromic sequences and cut DNA like molecular scissors.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which antibody is abundant in mother\'s colostrum and provides passive immunity to newborns?',
        options: ['IgE', 'IgA', 'IgM', 'IgD'],
        correctIndex: 1,
        explanation: 'Colostrum is rich in IgA antibodies, protecting the infant during initial days.',
      ),
      QuizQuestion(
        id: 5,
        question: 'According to the 10% Law of energy transfer in an ecosystem, how much energy passes to the next trophic level?',
        options: ['1%', '10%', '50%', '90%'],
        correctIndex: 1,
        explanation: 'Lindeman\'s 10% law states only ~10% of energy at one trophic level transfers to the next.',
      ),
      QuizQuestion(
        id: 6,
        question: 'Which genetic disorder is caused by trisomy of chromosome 21?',
        options: ['Turner\'s Syndrome', 'Down\'s Syndrome', 'Klinefelter\'s Syndrome', 'Haemophilia'],
        correctIndex: 1,
        explanation: 'Down\'s syndrome results from an extra copy of chromosome 21 (47 chromosomes total).',
      ),
    ],
    'english': [
      QuizQuestion(
        id: 1,
        question: 'In "The Last Lesson" by Alphonse Daudet, why was M. Hamel wearing his special green coat?',
        options: [
          'It was prize distribution day',
          'It was his last French lesson in Alsace',
          'The Mayor was visiting',
          'It was his birthday',
        ],
        correctIndex: 1,
        explanation: 'Berlin ordered only German to be taught in Alsace & Lorraine, making it M. Hamel\'s final French class.',
      ),
      QuizQuestion(
        id: 2,
        question: 'In Pablo Neruda\'s "Keeping Quiet", counting up to twelve symbolizes:',
        options: [
          'Twelve months or hours of calm introspection',
          'A sports countdown',
          'Twelve soldiers marching',
          'Total inactivity and death',
        ],
        correctIndex: 0,
        explanation: 'Twelve represents hours on a clock/months in a year — inviting universal stillness and reflection.',
      ),
      QuizQuestion(
        id: 3,
        question: 'In "The Rattrap", what did the peddler leave behind as a Christmas gift for Edla Willmansson?',
        options: [
          'A silver watch',
          'A small rattrap containing the stolen 30 kronor and a letter',
          'A pair of iron shoes',
          'A gold locket',
        ],
        correctIndex: 1,
        explanation: 'Touched by Edla\'s kindness, he returned the crofter\'s 30 kronor inside a rattrap signed "Captain von Stahle".',
      ),
      QuizQuestion(
        id: 4,
        question: 'What is the ideal word limit for a formal Notice in Class 12 Board Writing Skills?',
        options: ['20 words', '50 words', '150 words', '250 words'],
        correctIndex: 1,
        explanation: 'A standard CBSE Board Notice must be concise, boxed, and strictly within 50 words.',
      ),
      QuizQuestion(
        id: 5,
        question: 'In "My Mother at Sixty-Six", why does Kamala Das look outside at "young trees sprinting"?',
        options: [
          'She was bored in the car',
          'To distract herself from the painful fear of losing her aging mother',
          'She was sketching nature',
          'To check the weather',
        ],
        correctIndex: 1,
        explanation: 'The vibrant trees and merry children contrast with her pale, aging mother, easing her ache briefly.',
      ),
    ],
    'computer science': [
      QuizQuestion(
        id: 1,
        question: 'In Python, which data structure follows the LIFO (Last-In, First-Out) principle?',
        options: ['Queue', 'Stack', 'Dictionary', 'Set'],
        correctIndex: 1,
        explanation: 'A Stack inserts (push) and removes (pop) elements from the same top end — LIFO.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which Python file mode opens a binary file for writing and overwrites existing content?',
        options: ['"r"', '"w+"', '"wb"', '"ab"'],
        correctIndex: 2,
        explanation: '"wb" opens a file in binary write mode (creating it or truncating existing data).',
      ),
      QuizQuestion(
        id: 3,
        question: 'In SQL, which clause is used to filter groups created by GROUP BY?',
        options: ['WHERE', 'HAVING', 'ORDER BY', 'DISTINCT'],
        correctIndex: 1,
        explanation: 'WHERE filters individual rows before grouping; HAVING filters aggregated groups after GROUP BY.',
      ),
      QuizQuestion(
        id: 4,
        question: 'What is the output of Python expression: [10, 20, 30, 40][1:3]?',
        options: ['[10, 20]', '[20, 30]', '[20, 30, 40]', '[10, 20, 30]'],
        correctIndex: 1,
        explanation: 'List slicing [start:stop] includes index 1 (20) and index 2 (30), excluding stop index 3.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which network device connects two different networks and forwards packets using IP addresses?',
        options: ['Hub', 'Repeater', 'Router', 'Modem'],
        correctIndex: 2,
        explanation: 'A Router operates at the Network Layer and routes packets between networks using IP addresses.',
      ),
    ],
    'accountancy': [
      QuizQuestion(
        id: 1,
        question: 'In the absence of a Partnership Deed, interest on a partner\'s loan to the firm is allowed at:',
        options: ['0%', '6% p.a.', '10% p.a.', '12% p.a.'],
        correctIndex: 1,
        explanation: 'Under the Indian Partnership Act, 1932, interest on partner\'s loan is allowed at 6% per annum.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which ratio measures the short-term liquidity of a business?',
        options: ['Debt-Equity Ratio', 'Current Ratio', 'Return on Investment', 'Proprietary Ratio'],
        correctIndex: 1,
        explanation: 'Current Ratio = Current Assets / Current Liabilities (ideal benchmark 2:1) tests short-term solvency.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Revaluation Account prepared at the time of admission of a partner is a:',
        options: ['Real Account', 'Personal Account', 'Nominal Account', 'Suspense Account'],
        correctIndex: 2,
        explanation: 'Revaluation Account records gains/losses on revaluing assets & liabilities, so it is a Nominal Account.',
      ),
      QuizQuestion(
        id: 4,
        question: 'In a Cash Flow Statement (AS-3), issue of equity shares for cash is classified under:',
        options: ['Operating Activities', 'Investing Activities', 'Financing Activities', 'Cash Equivalents'],
        correctIndex: 2,
        explanation: 'Raising capital through shares or debentures changes capital structure → Financing Activity.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Sacrificing Ratio is calculated as:',
        options: [
          'New Ratio - Old Ratio',
          'Old Ratio - New Ratio',
          'Old Ratio + New Ratio',
          'Gaining Ratio × Old Ratio',
        ],
        correctIndex: 1,
        explanation: 'Sacrificing Ratio = Old Share - New Share, used to distribute incoming partner\'s goodwill premium.',
      ),
    ],
    'business studies': [
      QuizQuestion(
        id: 1,
        question: 'Who is known as the Father of Scientific Management?',
        options: ['Henri Fayol', 'F.W. Taylor', 'Peter Drucker', 'Abraham Maslow'],
        correctIndex: 1,
        explanation: 'Frederick Winslow Taylor pioneered Scientific Management (Science not Rule of Thumb, Time & Motion study).',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which principle of Henri Fayol states that an employee should receive orders from only one boss?',
        options: ['Unity of Direction', 'Unity of Command', 'Scalar Chain', 'Espirit de Corps'],
        correctIndex: 1,
        explanation: 'Unity of Command prevents dual subordination and confusion by ensuring one superior per subordinate.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Which regulatory body protects investors and regulates stock exchanges in India?',
        options: ['RBI', 'SEBI', 'IRDAI', 'TRAI'],
        correctIndex: 1,
        explanation: 'SEBI (Securities and Exchange Board of India) regulates capital markets and prevents insider trading.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which of the following is NOT one of the 4 Ps of Marketing Mix?',
        options: ['Product', 'Price', 'Place', 'Profit'],
        correctIndex: 3,
        explanation: 'The 4 Ps of Marketing Mix are Product, Price, Place, and Promotion.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Which function of management compares actual performance with planned standards?',
        options: ['Planning', 'Organising', 'Directing', 'Controlling'],
        correctIndex: 3,
        explanation: 'Controlling measures actual results against standards, analyzes deviations, and takes corrective action.',
      ),
    ],
    'economics': [
      QuizQuestion(
        id: 1,
        question: 'If Marginal Propensity to Consume (MPC) is 0.8, what is the value of the Investment Multiplier (k)?',
        options: ['2', '4', '5', '8'],
        correctIndex: 2,
        explanation: 'Multiplier k = 1 / (1 - MPC) = 1 / (1 - 0.8) = 1 / 0.2 = 5.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which of the following is a quantitative tool of Monetary Policy used by the RBI?',
        options: ['Repo Rate', 'Income Tax Rate', 'GST', 'Subsidies'],
        correctIndex: 0,
        explanation: 'Repo Rate, CRR, SLR, and Open Market Operations are monetary policy tools controlled by the RBI.',
      ),
      QuizQuestion(
        id: 3,
        question: 'National Income is formally defined as:',
        options: ['GDP at MP', 'NNP at FC', 'GNP at MP', 'NDP at MP'],
        correctIndex: 1,
        explanation: 'National Income = Net National Product at Factor Cost (NNP_FC).',
      ),
      QuizQuestion(
        id: 4,
        question: 'Economic Reforms (LPG — Liberalisation, Privatisation, Globalisation) were introduced in India in:',
        options: ['1951', '1975', '1991', '2001'],
        correctIndex: 2,
        explanation: 'India adopted the New Economic Policy (LPG reforms) in July 1991.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Fiscal Deficit equals Total Expenditure minus Total Receipts excluding:',
        options: ['Tax revenue', 'Borrowings', 'Non-tax revenue', 'Disinvestment'],
        correctIndex: 1,
        explanation: 'Fiscal Deficit shows the total borrowing requirements of the government during a fiscal year.',
      ),
    ],
    'history': [
      QuizQuestion(
        id: 1,
        question: 'The Great Bath, a famous architectural structure, was discovered at which Harappan site?',
        options: ['Harappa', 'Mohenjodaro', 'Lothal', 'Kalibangan'],
        correctIndex: 1,
        explanation: 'The Great Bath was excavated in the Citadel area of Mohenjodaro, likely used for ritual bathing.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Who deciphered the Brahmi and Kharosthi scripts in the 1830s?',
        options: ['Alexander Cunningham', 'James Prinsep', 'John Marshall', 'R.E.M. Wheeler'],
        correctIndex: 1,
        explanation: 'James Prinsep deciphered Brahmi and Kharosthi, unlocking Emperor Ashoka\'s inscriptions.',
      ),
      QuizQuestion(
        id: 3,
        question: 'The Ain-i-Akbari, a detailed chronicle of Akbar\'s administration, was written by:',
        options: ['Al-Biruni', 'Abul Fazl', 'Ibn Battuta', 'Faizi'],
        correctIndex: 1,
        explanation: 'Abul Fazl authored the Akbarnama, whose third volume is the Ain-i-Akbari.',
      ),
      QuizQuestion(
        id: 4,
        question: 'The Permanent Settlement of Bengal (1793) was introduced by:',
        options: ['Lord Dalhousie', 'Lord Cornwallis', 'Lord Wellesley', 'Warren Hastings'],
        correctIndex: 1,
        explanation: 'Lord Cornwallis introduced the Permanent Settlement fixing land revenue with Zamindars.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Who was the Chairman of the Drafting Committee of the Indian Constitution?',
        options: ['Dr. Rajendra Prasad', 'Dr. B.R. Ambedkar', 'Jawaharlal Nehru', 'Sardar Patel'],
        correctIndex: 1,
        explanation: 'Dr. B.R. Ambedkar chaired the Drafting Committee of the Constituent Assembly.',
      ),
    ],
    'political science': [
      QuizQuestion(
        id: 1,
        question: 'In which year did the USSR (Soviet Union) officially disintegrate?',
        options: ['1985', '1989', '1991', '1995'],
        correctIndex: 2,
        explanation: 'The Soviet Union dissolved in December 1991, ending the Cold War.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Where is the headquarters of ASEAN (Association of Southeast Asian Nations) located?',
        options: ['Bangkok', 'Jakarta', 'Singapore', 'Manila'],
        correctIndex: 1,
        explanation: 'The ASEAN Secretariat is located in Jakarta, Indonesia.',
      ),
      QuizQuestion(
        id: 3,
        question: 'Which body replaced the Planning Commission of India on January 1, 2015?',
        options: ['Finance Commission', 'NITI Aayog', 'Election Commission', 'NDC'],
        correctIndex: 1,
        explanation: 'NITI Aayog (National Institution for Transforming India) serves as the Government\'s policy think tank.',
      ),
      QuizQuestion(
        id: 4,
        question: 'How many permanent members with veto power are in the UN Security Council?',
        options: ['3', '5', '10', '15'],
        correctIndex: 1,
        explanation: 'The 5 permanent members (P5) are USA, Russia, UK, France, and China.',
      ),
      QuizQuestion(
        id: 5,
        question: 'The States Reorganisation Act of 1956 reorganized Indian states primarily on the basis of:',
        options: ['Religion', 'Language', 'Population size', 'Climate'],
        correctIndex: 1,
        explanation: 'The 1956 Act created 14 states and 6 UTs primarily along linguistic lines.',
      ),
    ],
    'geography': [
      QuizQuestion(
        id: 1,
        question: 'Which Indian state has the highest density of population as per the 2011 Census?',
        options: ['Uttar Pradesh', 'Bihar', 'West Bengal', 'Kerala'],
        correctIndex: 1,
        explanation: 'Bihar recorded the highest population density among Indian states (1,106 persons/sq km in 2011).',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which of the following is an example of a Quaternary economic activity?',
        options: ['Mining', 'Textile manufacturing', 'Research & Information Technology', 'Fishing'],
        correctIndex: 2,
        explanation: 'Quaternary activities involve knowledge-based services like R&D, data analytics, and IT.',
      ),
      QuizQuestion(
        id: 3,
        question: 'The Golden Quadrilateral highway project connects which four Indian metropolitan cities?',
        options: [
          'Delhi, Mumbai, Chennai, Kolkata',
          'Delhi, Jaipur, Pune, Bengaluru',
          'Mumbai, Hyderabad, Kochi, Surat',
          'Kolkata, Patna, Lucknow, Bhopal',
        ],
        correctIndex: 0,
        explanation: 'The 5,846 km Golden Quadrilateral links Delhi, Mumbai, Chennai, and Kolkata.',
      ),
      QuizQuestion(
        id: 4,
        question: 'Which mineral is popularly known as "Black Gold"?',
        options: ['Iron ore', 'Petroleum', 'Bauxite', 'Mica'],
        correctIndex: 1,
        explanation: 'Crude petroleum is called Black Gold due to its immense economic and energy value.',
      ),
      QuizQuestion(
        id: 5,
        question: 'The concept of "Neo-Determinism" (Stop-and-Go Determinism) was introduced by:',
        options: ['Friedrich Ratzel', 'Griffith Taylor', 'Vidal de la Blache', 'Ellen Semple'],
        correctIndex: 1,
        explanation: 'Griffith Taylor proposed Neo-Determinism as a middle path between environmental determinism and possibilism.',
      ),
    ],
  };

  static List<QuizQuestion> _generalBoardFallback(int studentClass, String subject) {
    return [
      QuizQuestion(
        id: 1,
        question: 'In Class $studentClass $subject Board exams, what is the most effective way to structure a 5-mark answer?',
        options: [
          'One long unformatted paragraph',
          'Clear heading, numbered key points, diagram/formula & conclusion',
          'Only one single sentence',
          'Skipping keywords and writing casually',
        ],
        correctIndex: 1,
        explanation: 'Board examiners award step marks for structured bullet points, highlighted keywords, and neat diagrams.',
      ),
      QuizQuestion(
        id: 2,
        question: 'Which revision technique gives the highest long-term memory retention for $subject?',
        options: [
          'Passive re-reading once',
          'Active recall (self-quizzing + spaced repetition)',
          'Cramming the night before',
          'Highlighting every line in the book',
        ],
        correctIndex: 1,
        explanation: 'Active recall forces your brain to retrieve concepts, strengthening exam-day memory.',
      ),
      QuizQuestion(
        id: 3,
        question: 'How should you use the 15-minute reading time before a Board examination?',
        options: [
          'Start writing immediately',
          'Scan all sections, mark confident questions, and plan time per section',
          'Look only at the last question',
          'Close the paper until the bell rings',
        ],
        correctIndex: 1,
        explanation: 'Smart reading time planning prevents end-of-exam rush and boosts accuracy.',
      ),
      QuizQuestion(
        id: 4,
        question: 'When solving an assertion-reason question in $subject, you should first verify:',
        options: [
          'The length of the sentence',
          'Whether Assertion and Reason are individually true before checking their link',
          'Always pick Option A',
          'Ignore the Reason statement',
        ],
        correctIndex: 1,
        explanation: 'Checking each statement independently first eliminates 2–3 wrong choices immediately.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Why are Previous Year Questions (PYQs) crucial for Class $studentClass $subject preparation?',
        options: [
          'They reveal high-weightage concepts and recurring board question patterns',
          'They replace reading the syllabus completely',
          'They are only for teachers',
          'They never repeat concepts',
        ],
        correctIndex: 0,
        explanation: 'Analyzing 5–10 years of PYQs highlights core syllabus concepts tested repeatedly by boards.',
      ),
    ];
  }
}
