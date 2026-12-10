/// Shared Class 10 & Class 12 NCERT chapter catalog guaranteeing at least
/// 10 chapters per subject across Quiz, Flashcards, and Cheat Sheet screens
/// (online merged with backend `/subjects`, and complete offline fallback).
class CurriculumCatalog {
  CurriculumCatalog._();

  static const Map<int, Map<String, List<String>>> chaptersByClass = {
    10: {
      'Mathematics': [
        'Real Numbers',
        'Polynomials & Quadratic Equations',
        'Pair of Linear Equations in Two Variables',
        'Arithmetic Progressions',
        'Triangles (Similarity & BPT)',
        'Coordinate Geometry',
        'Trigonometry & Heights/Distances',
        'Circles (Tangents & Theorems)',
        'Areas Related to Circles',
        'Surface Areas, Volumes & Statistics',
        'Probability',
      ],
      'Science': [
        'Chemical Reactions & Equations',
        'Acids, Bases and Salts',
        'Metals and Non-metals',
        'Carbon and its Compounds',
        'Life Processes & Heredity',
        'Control and Coordination',
        'How do Organisms Reproduce?',
        'Light — Reflection & Refraction',
        'The Human Eye and the Colourful World',
        'Electricity & Magnetic Effects',
        'Our Environment',
      ],
      'Social Science': [
        'The Rise of Nationalism in Europe',
        'Nationalism in India',
        'Print Culture and the Modern World',
        'Resources, Agriculture & Minerals',
        'Forest, Wildlife & Water Resources',
        'Manufacturing Industries & Lifelines',
        'Power Sharing & Federalism',
        'Gender, Religion, Caste & Political Parties',
        'Development & Sectors of Indian Economy',
        'Money, Credit & Globalisation',
      ],
      'English': [
        'Reading Comprehension & Grammar',
        'First Flight & Footprints Prose',
        'A Letter to God & Nelson Mandela',
        'Two Stories About Flying & Anne Frank',
        'Glimpses of India & Madam Rides the Bus',
        'The Sermon at Benares & The Proposal',
        'First Flight Poetry (Dust of Snow to Amanda!)',
        'The Trees, Fog & Custard the Dragon',
        'A Triumph of Surgery & The Thief\'s Story',
        'Footprints Without Feet, Bholi & The Necklace',
      ],
      'Hindi': [
        'Kshitij & Kritika Sahitya',
        'Surdas ke Pad & Ram-Lakshman-Parshuram Samvad',
        'Aatmakathya, Utsah & At Nahi Rahi Hai',
        'Yah Danturit Muskan & Sangatkar',
        'Netaji ka Chashma & Balgobin Bhagat',
        'Lakhnavi Andaaz & Ek Kahani Yah Bhi',
        'Naubatkhane mein Ibadat & Sanskriti',
        'Mata ka Aanchal & Sana Sana Hath Jodi',
        'Vyakaran: Vakya Bhed, Vachya, Pad Parichay & Alankar',
        'Patra, Anuchhed, Vigyapan & Swavritt Lekhan',
      ],
      'Computer Applications/IT': [
        'Internet Basics & Web Services',
        'HTML5 Fundamentals & Formatting',
        'Tables, Lists & Forms in HTML',
        'Cascading Style Sheets (CSS)',
        'Cyber Ethics, Security & Digital Footprint',
        'Digital Documentation (Styles & Templates)',
        'Electronic Spreadsheet (Macros & Solver)',
        'Database Management System (RDBMS & SQL)',
        'Web Applications & Networking',
        'Workplace Safety & Communication Skills',
      ],
      'Sanskrit': [
        'Shuchiparyavaranam',
        'Buddhirbalavati Sada',
        'Shishulalanam & Janani Tulyavatsala',
        'Subhashitani',
        'Sauhardam Prakriteh Shobha',
        'Vichitrah Sakshi & Suktayah',
        'Anyoktayah & Bhukampavibhishika',
        'Sandhi & Samas Prakaranam',
        'Pratyaya, Vachya & Samaya Lekhanam',
        'Apathit Avabodhanam, Patra & Chitra Varnanam',
      ],
    },
    12: {
      'Mathematics': [
        'Relations, Functions & Matrices',
        'Inverse Trigonometric Functions',
        'Determinants & System of Linear Equations',
        'Calculus — Continuity, Differentiation & Integrals',
        'Applications of Derivatives (Maxima & Minima)',
        'Integrals & Definite Integration',
        'Applications of Integrals (Area Under Curves)',
        'Differential Equations',
        'Vectors & 3D Geometry',
        'Probability & Linear Programming',
      ],
      'Physics': [
        'Electric Charges, Fields & Gauss\'s Law',
        'Electrostatic Potential & Capacitance',
        'Current Electricity & Magnetism',
        'Moving Charges, Magnetism & Matter',
        'Electromagnetic Induction & Alternating Current',
        'Electromagnetic Waves',
        'Ray & Wave Optics',
        'Dual Nature of Radiation & Matter',
        'Atoms & Nuclei',
        'Dual Nature, Atoms & Semiconductors',
      ],
      'Chemistry': [
        'Solutions & Electrochemistry',
        'Electrochemistry & Nernst Equation',
        'Chemical Kinetics & Coordination Compounds',
        'd- and f-Block Elements',
        'Coordination Compounds & Crystal Field Theory',
        'Haloalkanes and Haloarenes',
        'Alcohols, Phenols and Ethers',
        'Aldehydes, Ketones & Carboxylic Acids',
        'Amines & Diazonium Salts',
        'Biomolecules (Carbohydrates, Proteins & Nucleic Acids)',
      ],
      'Biology': [
        'Sexual Reproduction in Flowering Plants',
        'Human Reproduction & Reproductive Health',
        'Principles of Inheritance and Variation',
        'Molecular Basis of Inheritance',
        'Evolution',
        'Human Health and Disease',
        'Microbes in Human Welfare',
        'Biotechnology: Principles & Applications',
        'Organisms and Populations',
        'Ecosystem, Biodiversity & Conservation',
      ],
      'Accountancy': [
        'Accounting for Partnership Firms: Fundamentals',
        'Partnership Firms & Goodwill',
        'Admission of a Partner',
        'Retirement and Death of a Partner',
        'Dissolution of a Partnership Firm',
        'Company Accounts: Issue of Shares',
        'Issue and Redemption of Debentures',
        'Financial Statements & Comparative Tools',
        'Accounting Ratios & Analysis',
        'Company Accounts & Cash Flow Statement',
      ],
      'Business Studies': [
        'Nature and Significance of Management',
        'Principles of Management & Marketing',
        'Business Environment',
        'Planning & Organising',
        'Staffing',
        'Directing',
        'Controlling',
        'Financial Management',
        'Financial Markets',
        'Marketing Management & Consumer Protection',
      ],
      'Economics': [
        'National Income & Money Banking',
        'Money and Banking (RBI & Credit Creation)',
        'Determination of Income and Employment',
        'Government Budget and the Economy',
        'Balance of Payments & Foreign Exchange',
        'Indian Economy on the Eve of Independence',
        'Indian Economy (1950–1990) & LPG Reforms',
        'Human Capital Formation & Rural Development',
        'Employment & Sustainable Development',
        'Comparative Development: India, China & Pakistan',
      ],
      'English': [
        'Flamingo, Vistas & Unseen Comprehension',
        'The Last Lesson & Lost Spring',
        'Deep Water & The Rattrap',
        'Indigo, Poets and Pancakes & Going Places',
        'The Interview & Flamingo Poetry',
        'A Roadside Stand & Aunt Jennifer\'s Tigers',
        'The Third Level & The Tiger King',
        'Journey to the End of the Earth & The Enemy',
        'On the Face of It & Memories of Childhood',
        'Creative Writing: Notice, Invitations, Letters, Report & Article',
      ],
      'History': [
        'Bricks, Beads and Bones (Harappan Civilisation)',
        'Kings, Farmers and Towns',
        'Kinship, Caste and Class',
        'Thinkers, Beliefs and Buildings',
        'Through the Eyes of Travellers',
        'Bhakti-Sufi Traditions',
        'An Imperial Capital: Vijayanagara',
        'Peasants, Zamindars and the State (Mughals)',
        'Colonialism, Countryside & Rebels of 1857',
        'Mahatma Gandhi & Framing the Constitution',
      ],
      'Political Science': [
        'The End of Bipolarity',
        'Contemporary Centres of Power',
        'Contemporary South Asia',
        'International Organisations',
        'Security, Environment & Globalisation',
        'Challenges of Nation Building',
        'Era of One-Party Dominance & Planned Development',
        'India\'s External Relations',
        'Crisis of Democratic Order (1975 Emergency)',
        'Regional Aspirations & Recent Developments',
      ],
      'Geography': [
        'Human Geography: Nature and Scope',
        'The World Population & Human Development',
        'Primary Activities',
        'Secondary, Tertiary & Quaternary Activities',
        'Transport, Communication & International Trade',
        'India: Population & Human Settlements',
        'Land Resources, Agriculture & Water Resources',
        'Mineral and Energy Resources',
        'Planning & Sustainable Development in India',
        'Transport, Trade & Geographical Perspective on Issues',
      ],
      'Computer Science': [
        'Python File Handling, Stacks & SQL',
        'Revision of Python & Functions',
        'Exception Handling in Python',
        'Text File Handling (read, write, seek)',
        'Binary & CSV File Operations',
        'Data Structures: Stacks (LIFO)',
        'Computer Networks & Protocols',
        'Relational Database & SQL Queries',
        'SQL Joins & Table Constraints',
        'Interface Python with MySQL',
      ],
      'Hindi': [
        'Aatmparichay & Ek Geet (Harivansh Rai Bachchan)',
        'Patang, Kavita ke Bahane & Camere mein Band Apahij',
        'Usha, Badal Rag & Kavitavali-Lakshman Murchha',
        'Rubaiyan & Chhota Mera Khet / Bagulon ke Pankh',
        'Bhaktin & Bazar Darshan',
        'Kale Megha Pani De & Pahalwan ki Dholak',
        'Shirish ke Phool & Shram Vibhajan aur Jati Pratha',
        'Vitan: Silver Wedding, Joojh & Ateet mein Dabe Paon',
        'Abhivyakti aur Madhyam (Patrakarita & Rachnatmak Lekhan)',
        'Apathit Gadyansh, Padyansh & Aupcharik Patra Lekhan',
      ],
    },
  };

  static const Map<String, String> _aliases = {
    'math': 'Mathematics',
    'maths': 'Mathematics',
    'sst': 'Social Science',
    'social': 'Social Science',
    'computer': 'Computer Applications/IT',
    'information technology': 'Computer Applications/IT',
    'it': 'Computer Applications/IT',
    'informatics': 'Computer Science',
    'cs': 'Computer Science',
    'english': 'English',
    'hindi': 'Hindi',
    'sanskrit': 'Sanskrit',
    'science': 'Science',
    'physics': 'Physics',
    'chemistry': 'Chemistry',
    'biology': 'Biology',
    'accountancy': 'Accountancy',
    'accounts': 'Accountancy',
    'business': 'Business Studies',
    'economics': 'Economics',
    'history': 'History',
    'political': 'Political Science',
    'civics': 'Political Science',
    'geography': 'Geography',
  };

  /// Returns at least 10 chapter titles for any subject in Class 10 or 12.
  static List<String> chaptersForSubject(int studentClass, String subjectName) {
    final clsMap = chaptersByClass[studentClass] ?? chaptersByClass[10]!;
    final norm = subjectName.trim().toLowerCase();

    for (final entry in clsMap.entries) {
      final kl = entry.key.toLowerCase();
      if (kl == norm || (norm.isNotEmpty && norm.contains(kl)) || (norm.isNotEmpty && kl.contains(norm))) {
        return List<String>.from(entry.value);
      }
    }

    for (final alias in _aliases.entries) {
      if (norm.contains(alias.key) && clsMap.containsKey(alias.value)) {
        return List<String>.from(clsMap[alias.value]!);
      }
    }

    if (norm.contains('computer') || norm.contains('informatics') || norm == 'it') {
      for (final candidate in ['Computer Science', 'Computer Applications/IT']) {
        if (clsMap.containsKey(candidate)) {
          return List<String>.from(clsMap[candidate]!);
        }
      }
    }

    // Fallback for custom/regional/elective subjects: always provide 10 units
    final label = subjectName.trim().isNotEmpty ? subjectName.trim() : 'Subject';
    return [
      'Unit 1: Core Fundamentals of $label',
      'Unit 2: Foundational Concepts & Principles',
      'Unit 3: Key Theories & Analytical Methods',
      'Unit 4: Applied Concepts in $label',
      'Unit 5: Intermediate Problem Solving',
      'Unit 6: Case-Based & Assertion Questions',
      'Unit 7: Advanced Topics & Synthesis',
      'Unit 8: Diagrams, Formats & Presentation',
      'Unit 9: Previous Year Board Questions (PYQs)',
      'Unit 10: Full-Syllabus Revision & Mock Drill',
    ];
  }

  /// Ensures [existing] contains at least [minCount] chapters by topping up
  /// from [chaptersForSubject] without duplicating titles.
  static List<String> ensureMinimumChapters(
    int studentClass,
    String subjectName,
    List<String> existing, {
    int minCount = 10,
  }) {
    final merged = <String>[];
    final seen = <String>{};
    for (final c in existing) {
      final trimmed = c.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
        merged.add(trimmed);
      }
    }
    if (merged.length < minCount) {
      for (final c in chaptersForSubject(studentClass, subjectName)) {
        if (seen.add(c.toLowerCase())) {
          merged.add(c);
        }
      }
    }
    return merged;
  }
}
