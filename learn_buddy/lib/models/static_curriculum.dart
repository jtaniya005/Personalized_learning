/// Complete static NCERT chapter catalog for Class 10 & Class 12.
/// Used across Flashcards, 1-Page Cheat Sheets, AI Quiz, Oral Viva, and Progress
/// so every Science (PCM/PCB), Humanities, Commerce, and Class 10 subject has
/// its full board syllabus directly available offline on the frontend.
class StaticCurriculum {
  StaticCurriculum._();

  static const Map<String, List<String>> class12Chapters = {
    'Physics': [
      'Electric Charges and Fields',
      'Electrostatic Potential and Capacitance',
      'Current Electricity',
      'Moving Charges and Magnetism',
      'Magnetism and Matter',
      'Electromagnetic Induction',
      'Alternating Current',
      'Electromagnetic Waves',
      'Ray Optics and Optical Instruments',
      'Wave Optics',
      'Dual Nature of Radiation and Matter',
      'Atoms',
      'Nuclei',
      'Semiconductor Electronics',
    ],
    'Chemistry': [
      'Solutions',
      'Electrochemistry',
      'Chemical Kinetics',
      'The d- and f-Block Elements',
      'Coordination Compounds',
      'Haloalkanes and Haloarenes',
      'Alcohols, Phenols and Ethers',
      'Aldehydes, Ketones and Carboxylic Acids',
      'Amines',
      'Biomolecules',
    ],
    'Mathematics': [
      'Relations and Functions',
      'Inverse Trigonometric Functions',
      'Matrices',
      'Determinants',
      'Continuity and Differentiability',
      'Application of Derivatives',
      'Integrals',
      'Application of Integrals',
      'Differential Equations',
      'Vector Algebra',
      'Three Dimensional Geometry',
      'Linear Programming',
      'Probability',
    ],
    'Biology': [
      'Sexual Reproduction in Flowering Plants',
      'Human Reproduction',
      'Reproductive Health',
      'Principles of Inheritance and Variation',
      'Molecular Basis of Inheritance',
      'Evolution',
      'Human Health and Disease',
      'Microbes in Human Welfare',
      'Biotechnology: Principles and Processes',
      'Biotechnology and its Applications',
      'Organisms and Populations',
      'Ecosystem',
      'Biodiversity and Conservation',
    ],
    'History': [
      'Bricks, Beads and Bones (Harappan Civilisation)',
      'Kings, Farmers and Towns',
      'Kinship, Caste and Class',
      'Thinkers, Beliefs and Buildings',
      'Through the Eyes of Travellers',
      'Bhakti-Sufi Traditions',
      'An Imperial Capital: Vijayanagara',
      'Peasants, Zamindars and the State',
      'Colonialism and the Countryside',
      'Rebels and the Raj (1857)',
      'Mahatma Gandhi and the Nationalist Movement',
      'Framing the Constitution',
    ],
    'Political Science': [
      'The End of Bipolarity',
      'Contemporary Centres of Power',
      'Contemporary South Asia',
      'International Organisations',
      'Security in the Contemporary World',
      'Environment and Natural Resources',
      'Globalisation',
      'Challenges of Nation Building',
      'Era of One-Party Dominance',
      'Politics of Planned Development',
      'India\'s External Relations',
      'Challenges to and Restoration of the Congress System',
      'The Crisis of Democratic Order',
      'Regional Aspirations',
      'Recent Developments in Indian Politics',
    ],
    'Geography': [
      'Human Geography: Nature and Scope',
      'The World Population: Distribution, Density and Growth',
      'Human Development',
      'Primary Activities',
      'Secondary Activities',
      'Tertiary and Quaternary Activities',
      'Transport and Communication',
      'International Trade',
      'Population: Distribution, Density, Growth and Composition (India)',
      'Human Settlements',
      'Land Resources and Agriculture',
      'Water Resources',
      'Mineral and Energy Resources',
      'Planning and Sustainable Development in Indian Context',
      'Geographical Perspective on Selected Issues and Problems',
    ],
    'Economics': [
      'Introduction to Macroeconomics',
      'National Income Accounting',
      'Money and Banking',
      'Determination of Income and Employment',
      'Government Budget and the Economy',
      'Open Economy Macroeconomics',
      'Indian Economy on the Eve of Independence',
      'Indian Economy (1950–1990)',
      'Economic Reforms Since 1991 (LPG)',
      'Human Capital Formation in India',
      'Rural Development',
      'Employment: Growth, Informalisation and Other Issues',
      'Environment and Sustainable Development',
      'Comparative Development Experiences of India and Its Neighbours',
    ],
    'Accountancy': [
      'Accounting for Partnership: Basic Concepts',
      'Reconstitution of a Partnership Firm: Admission of a Partner',
      'Retirement and Death of a Partner',
      'Dissolution of Partnership Firm',
      'Accounting for Share Capital',
      'Issue and Redemption of Debentures',
      'Financial Statements of a Company',
      'Accounting Ratios',
      'Cash Flow Statement',
    ],
    'Business Studies': [
      'Nature and Significance of Management',
      'Principles of Management',
      'Business Environment',
      'Planning',
      'Organising',
      'Staffing',
      'Directing',
      'Controlling',
      'Financial Management',
      'Financial Markets',
      'Marketing',
      'Consumer Protection',
    ],
    'English': [
      'Flamingo Prose (The Last Lesson, Lost Spring, Deep Water)',
      'Flamingo Prose (The Rattrap, Indigo, Going Places)',
      'Flamingo Poetry (My Mother at Sixty-Six, Keeping Quiet, A Thing of Beauty)',
      'Vistas (The Third Level, The Tiger King, On the Face of It)',
      'Reading Comprehension & Unseen Passages',
      'Writing Skills (Notice, Invitations, Letters, Articles & Reports)',
    ],
    'Computer Science': [
      'Exception Handling in Python',
      'File Handling in Python (Text, Binary & CSV)',
      'Data Structures: Stack',
      'Computer Networks & Protocols',
      'Database Concepts & Relational Model',
      'Structured Query Language (SQL)',
      'Interface Python with MySQL',
    ],
  };

  static const Map<String, List<String>> class10Chapters = {
    'Mathematics': [
      'Real Numbers',
      'Polynomials',
      'Pair of Linear Equations in Two Variables',
      'Quadratic Equations',
      'Arithmetic Progressions',
      'Triangles',
      'Coordinate Geometry',
      'Introduction to Trigonometry',
      'Some Applications of Trigonometry',
      'Circles',
      'Areas Related to Circles',
      'Surface Areas and Volumes',
      'Statistics',
      'Probability',
    ],
    'Science': [
      'Chemical Reactions and Equations',
      'Acids, Bases and Salts',
      'Metals and Non-metals',
      'Carbon and its Compounds',
      'Life Processes',
      'Control and Coordination',
      'How do Organisms Reproduce?',
      'Heredity',
      'Light — Reflection and Refraction',
      'The Human Eye and the Colourful World',
      'Electricity',
      'Magnetic Effects of Electric Current',
      'Our Environment',
    ],
    'Social Science': [
      'The Rise of Nationalism in Europe',
      'Nationalism in India',
      'The Making of a Global World',
      'Print Culture and the Modern World',
      'Resources and Development',
      'Agriculture',
      'Minerals and Energy Resources',
      'Manufacturing Industries',
      'Power Sharing',
      'Federalism',
      'Political Parties',
      'Sectors of the Indian Economy & Money and Credit',
    ],
    'English': [
      'First Flight Prose (A Letter to God, Nelson Mandela, Glimpses of India)',
      'First Flight Poetry (Dust of Snow, Fire and Ice, Amanda)',
      'Footprints Without Feet (A Triumph of Surgery, The Thief\'s Story, Bholi)',
      'Grammar (Tenses, Modals, Subject-Verb Concord, Reported Speech)',
      'Reading Comprehension & Analytical Paragraph',
      'Formal Letters (Editor, Complaint, Order & Enquiry)',
    ],
    'Hindi': [
      'Kshitij Kavya Khand (Surdas, Tulsidas, Nirala)',
      'Kshitij Gadya Khand (Netaji ka Chashma, Balgobin Bhagat)',
      'Kritika (Mata ka Anchal, Sana Sana Hath Jodi)',
      'Vyakaran (Rachna ke Aadhar par Vakya, Vachya, Pad Parichay, Alankar)',
      'Lekhan Kaushal (Anuchhed, Patra, Vigyapan & Sandesh)',
    ],
    'Computer Applications': [
      'Networking & Internet Services',
      'HTML & CSS Web Designing',
      'Cyber Ethics & Online Safety',
      'Scratch & Python Basics',
    ],
    'Information Technology': [
      'Digital Documentation (Advanced)',
      'Electronic Spreadsheet (Advanced)',
      'Database Management System (RDBMS & SQL)',
      'Web Applications and Security',
    ],
  };

  /// Canonical subject lookup supporting aliases like "Polity", "Maths", "Bio", "Eco", etc.
  static String canonicalSubject(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('math')) return 'Mathematics';
    if (s.contains('phys')) return 'Physics';
    if (s.contains('chem')) return 'Chemistry';
    if (s.contains('bio')) return 'Biology';
    if (s.contains('hist')) return 'History';
    if (s.contains('polit') || s.contains('polity') || s.contains('civic')) {
      return 'Political Science';
    }
    if (s.contains('geog')) return 'Geography';
    if (s.contains('econ')) return 'Economics';
    if (s.contains('account')) return 'Accountancy';
    if (s.contains('business')) return 'Business Studies';
    if (s.contains('social') || s == 'sst') return 'Social Science';
    if (s.contains('computer app')) return 'Computer Applications';
    if (s.contains('computer') || s.contains('informatics') || s == 'cs') {
      return 'Computer Science';
    }
    if (s.contains('information tech') || s == 'it') {
      return 'Information Technology';
    }
    if (s.contains('science')) return 'Science';
    if (s.contains('eng')) return 'English';
    if (s.contains('hindi')) return 'Hindi';
    return raw.trim();
  }

  /// Returns the complete static NCERT chapter list for the given class & subject.
  static List<String> getChapters(int studentClass, String subject) {
    final canon = canonicalSubject(subject);
    if (studentClass == 12) {
      final list = class12Chapters[canon] ?? class10Chapters[canon];
      if (list != null && list.isNotEmpty) return List<String>.from(list);
    } else {
      final list = class10Chapters[canon] ?? class12Chapters[canon];
      if (list != null && list.isNotEmpty) return List<String>.from(list);
    }
    return [
      '$subject Core Fundamentals',
      '$subject Important Concepts & Formulas',
      '$subject Board PYQs & Practice',
    ];
  }

  /// Returns default subjects for a Class 10 or Class 12 student (by stream if Class 12).
  static List<String> defaultSubjects({required int studentClass, String? stream}) {
    if (studentClass == 10) {
      return ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
    }
    final st = (stream ?? '').toLowerCase();
    if (st.contains('pcb') || st.contains('bio') || st.contains('medical')) {
      return ['Physics', 'Chemistry', 'Biology', 'English'];
    }
    if (st.contains('pcmb')) {
      return ['Physics', 'Chemistry', 'Mathematics', 'Biology', 'English'];
    }
    if (st.contains('comm')) {
      return ['Accountancy', 'Business Studies', 'Economics', 'English'];
    }
    if (st.contains('human') || st.contains('art')) {
      return ['History', 'Political Science', 'Geography', 'Economics', 'English'];
    }
    return ['Physics', 'Chemistry', 'Mathematics', 'English'];
  }
}
