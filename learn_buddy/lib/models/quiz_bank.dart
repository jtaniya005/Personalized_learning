import 'dart:math';
import 'mock_data.dart';
import 'static_study_bank.dart';

part 'quiz_bank_extra.dart';

class _ChapterQuizSet {
  final int studentClass; // 10 or 12 (0 = any)
  final String subjectKey;
  final List<String> keywords;
  final List<QuizQuestion> questions;

  const _ChapterQuizSet({
    required this.studentClass,
    required this.subjectKey,
    required this.keywords,
    required this.questions,
  });
}

/// Instant, Chapter- & Subject-Matched Board-Exam MCQ Bank for Class 10 & Class 12.
/// Strictly matches the chosen Subject + Chapter/Topic so questions never mix across chapters.
class QuizBank {
  QuizBank._();

  static List<QuizQuestion> getQuestions({
    required int studentClass,
    required String subject,
    String chapter = '',
    String difficulty = 'medium',
    int count = 5,
  }) {
    // 0. Exact static chapter-pack bank (ALL 106 NCERT Class 12 Science & Humanities chapters)
    final staticChapterQs = StaticStudyBank.getQuizQuestions(
      studentClass: studentClass,
      subject: subject,
      chapter: chapter,
      difficulty: difficulty,
      count: count,
    );
    if (staticChapterQs != null && staticChapterQs.isNotEmpty) {
      return staticChapterQs;
    }

    final subjKey = _normalizeSubjectKey(subject);
    final chapLower = chapter.trim().toLowerCase();

    // 1. Strict Class + Subject + Chapter keyword match (highest accuracy)
    List<QuizQuestion>? matched = _findBestChapterSet(
      studentClass: studentClass,
      subjectKey: subjKey,
      chapLower: chapLower,
      strictClass: true,
    );

    // 2. Cross-class Subject + Chapter keyword match (e.g., Optics / Electricity / Trigonometry)
    matched ??= _findBestChapterSet(
      studentClass: studentClass,
      subjectKey: subjKey,
      chapLower: chapLower,
      strictClass: false,
    );

    // 3. Subject-level bank (same class first, then cross-class)
    if (matched == null) {
      final sameClassSets = _allChapterSets
          .where((s) => s.studentClass == studentClass && s.subjectKey == subjKey)
          .expand((s) => s.questions)
          .toList();
      if (sameClassSets.isNotEmpty) {
        matched = sameClassSets;
      } else {
        final anyClassSets = _allChapterSets
            .where((s) => s.subjectKey == subjKey)
            .expand((s) => s.questions)
            .toList();
        if (anyClassSets.isNotEmpty) {
          matched = anyClassSets;
        }
      }
    }

    // 4. General topic-tailored fallback for custom State Board subjects
    matched ??= _generalBoardFallback(studentClass, subject, chapter);

    final shuffled = List<QuizQuestion>.from(matched)..shuffle(Random());
    final picked = shuffled.take(count.clamp(1, shuffled.length)).toList();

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

  static List<QuizQuestion>? _findBestChapterSet({
    required int studentClass,
    required String subjectKey,
    required String chapLower,
    required bool strictClass,
  }) {
    if (chapLower.isEmpty) return null;
    int bestScore = 0;
    List<QuizQuestion>? bestQuestions;

    for (final set in _allChapterSets) {
      if (strictClass && set.studentClass != studentClass) continue;
      if (set.subjectKey != subjectKey) continue;
      int score = 0;
      for (final kw in set.keywords) {
        if (chapLower.contains(kw)) {
          score += kw.length >= 5 ? 3 : 2;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestQuestions = set.questions;
      }
    }
    return bestScore > 0 ? bestQuestions : null;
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
    if (s.contains('polit') || s.contains('polity') || s.contains('civic')) {
      return 'political science';
    }
    if (s.contains('geog')) return 'geography';
    return s;
  }

  static final List<_ChapterQuizSet> _allChapterSets = [
    ..._chapterSets,
    ..._extraChapterSets,
  ];

  static const List<_ChapterQuizSet> _chapterSets = [
    // ══════════════════════════════════════════════════════════════
    // CLASS 10 — MATHEMATICS
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'mathematics',
      keywords: ['real number', 'euclid', 'hcf', 'lcm', 'irrational', 'prime'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'The HCF of 96 and 404 by prime factorisation is:',
          options: ['2', '4', '8', '16'],
          correctIndex: 1,
          explanation: '96 = 2⁵ × 3 and 404 = 2² × 101, so HCF = 2² = 4.',
        ),
        QuizQuestion(
          id: 2,
          question: 'If HCF(306, 657) = 9, what is LCM(306, 657)?',
          options: ['22338', '18426', '24318', '20106'],
          correctIndex: 0,
          explanation: 'Using HCF × LCM = a × b: LCM = (306 × 657) / 9 = 34 × 657 = 22338.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which of the following is an irrational number?',
          options: ['0.375', '√49', '3 + 2√5', '22/7'],
          correctIndex: 2,
          explanation: 'Since √5 is irrational, 3 + 2√5 is also irrational (non-terminating, non-repeating).',
        ),
        QuizQuestion(
          id: 4,
          question: 'For any natural number n, 6ⁿ can NEVER end with the digit:',
          options: ['6', '0', '36', 'None of these'],
          correctIndex: 1,
          explanation: 'To end with 0, a number must have both 2 and 5 as prime factors. 6ⁿ = (2 × 3)ⁿ lacks 5.',
        ),
        QuizQuestion(
          id: 5,
          question: 'According to the Fundamental Theorem of Arithmetic, every composite number can be expressed uniquely as a product of:',
          options: ['Even numbers', 'Odd numbers', 'Primes (apart from order)', 'Perfect squares'],
          correctIndex: 2,
          explanation: 'Every composite number has a unique prime factorisation irrespective of factor order.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'mathematics',
      keywords: ['polynomial', 'quadratic', 'root', 'zeroes', 'discriminant', 'equation'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'If the discriminant D = b² - 4ac of ax² + bx + c = 0 is zero, the quadratic equation has:',
          options: ['Two distinct real roots', 'Two equal real roots', 'No real roots', 'Infinite roots'],
          correctIndex: 1,
          explanation: 'When D = 0, both roots equal -b / (2a), giving two real and equal roots.',
        ),
        QuizQuestion(
          id: 2,
          question: 'If α and β are zeroes of polynomial x² - 5x + 6, then α + β equals:',
          options: ['-5', '5', '6', '-6'],
          correctIndex: 1,
          explanation: 'Sum of zeroes α + β = -b / a = -(-5) / 1 = 5.',
        ),
        QuizQuestion(
          id: 3,
          question: 'For what value of k does x² + 4x + k = 0 have equal real roots?',
          options: ['2', '4', '8', '16'],
          correctIndex: 1,
          explanation: 'For equal roots, D = b² - 4ac = 0 ⇒ 16 - 4(1)(k) = 0 ⇒ k = 4.',
        ),
        QuizQuestion(
          id: 4,
          question: 'The product of zeroes of the quadratic polynomial 2x² - 7x + 3 is:',
          options: ['7/2', '-7/2', '3/2', '-3/2'],
          correctIndex: 2,
          explanation: 'Product of zeroes αβ = c / a = 3 / 2.',
        ),
        QuizQuestion(
          id: 5,
          question: 'A quadratic polynomial whose sum of zeroes is -3 and product of zeroes is 2 is:',
          options: ['x² + 3x + 2', 'x² - 3x + 2', 'x² + 3x - 2', 'x² - 3x - 2'],
          correctIndex: 0,
          explanation: 'Polynomial = x² - (sum)x + (product) = x² - (-3)x + 2 = x² + 3x + 2.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'mathematics',
      keywords: ['trig', 'height', 'distance', 'elevation', 'sin', 'cos', 'tan'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'What is the value of sin² 30° + cos² 30°?',
          options: ['0', '1/2', '1', '√3/2'],
          correctIndex: 2,
          explanation: 'By the identity sin² θ + cos² θ = 1, the value is always 1 for any angle θ.',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the value of 9 sec² A - 9 tan² A?',
          options: ['1', '9', '8', '0'],
          correctIndex: 1,
          explanation: '9(sec² A - tan² A) = 9(1) = 9 since 1 + tan² A = sec² A.',
        ),
        QuizQuestion(
          id: 3,
          question: 'If the shadow of a vertical pole equals its height, the angle of elevation of the Sun is:',
          options: ['30°', '45°', '60°', '90°'],
          correctIndex: 1,
          explanation: 'tan θ = Height / Shadow = 1 ⇒ θ = 45°.',
        ),
        QuizQuestion(
          id: 4,
          question: 'If sin A = 3/5 (where A is acute), what is cos A?',
          options: ['4/5', '3/4', '5/4', '2/5'],
          correctIndex: 0,
          explanation: 'cos A = √(1 - sin² A) = √(1 - 9/25) = √(16/25) = 4/5.',
        ),
        QuizQuestion(
          id: 5,
          question: 'What is the value of (2 tan 30°) / (1 + tan² 30°)?',
          options: ['sin 60°', 'cos 60°', 'tan 60°', 'sin 30°'],
          correctIndex: 0,
          explanation: '2(1/√3) / (1 + 1/3) = (2/√3) / (4/3) = √3/2 = sin 60°.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'mathematics',
      keywords: ['surface', 'volume', 'statistic', 'mean', 'median', 'mode', 'solid', 'mensuration'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'What is the empirical relationship between Mean, Median, and Mode?',
          options: [
            'Mode = 3 Median - 2 Mean',
            'Mode = 2 Median - 3 Mean',
            'Median = 3 Mode - 2 Mean',
            'Mean = 3 Median - 2 Mode',
          ],
          correctIndex: 0,
          explanation: 'The standard empirical relation is 3 Median = Mode + 2 Mean ⇒ Mode = 3 Median - 2 Mean.',
        ),
        QuizQuestion(
          id: 2,
          question: 'If a cone and a cylinder have equal base radius r and equal height h, the ratio of their volumes (Cone : Cylinder) is:',
          options: ['1 : 2', '1 : 3', '2 : 3', '3 : 1'],
          correctIndex: 1,
          explanation: 'V_cone = (1/3)πr²h and V_cylinder = πr²h, so their ratio is 1 : 3.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Total Surface Area of a solid hemisphere of radius r is:',
          options: ['2πr²', '3πr²', '4πr²', '(2/3)πr³'],
          correctIndex: 1,
          explanation: 'TSA of solid hemisphere = Curved surface area (2πr²) + flat circular base (πr²) = 3πr².',
        ),
        QuizQuestion(
          id: 4,
          question: 'A fair die is thrown once. What is the probability of getting a prime number?',
          options: ['1/6', '1/3', '1/2', '2/3'],
          correctIndex: 2,
          explanation: 'Prime numbers on a die are {2, 3, 5} → 3/6 = 1/2.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Two cubes each of volume 64 cm³ are joined end to end. What is the length of the resulting cuboid?',
          options: ['4 cm', '8 cm', '12 cm', '16 cm'],
          correctIndex: 1,
          explanation: 'Side of each cube a = ∛64 = 4 cm. Joining two cubes gives length = 4 + 4 = 8 cm.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 10 — SCIENCE
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'science',
      keywords: ['chemical', 'reaction', 'equation', 'redox', 'corrosion', 'rancidity'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Which gas is evolved when dilute hydrochloric acid reacts with zinc granules?',
          options: ['Oxygen', 'Carbon dioxide', 'Hydrogen', 'Chlorine'],
          correctIndex: 2,
          explanation: 'Zn + 2HCl → ZnCl₂ + H₂↑. Hydrogen burns with a characteristic pop sound.',
        ),
        QuizQuestion(
          id: 2,
          question: 'The reaction Fe₂O₃ + 2Al → Al₂O₃ + 2Fe is an example of a:',
          options: ['Combination reaction', 'Double displacement reaction', 'Decomposition reaction', 'Displacement reaction'],
          correctIndex: 3,
          explanation: 'More reactive Aluminium displaces Iron from iron(III) oxide (Thermite reaction).',
        ),
        QuizQuestion(
          id: 3,
          question: 'Why are chips packets flushed with Nitrogen gas?',
          options: ['To add flavour', 'To prevent oxidation (rancidity) of fats and oils', 'To increase weight', 'To cool the chips'],
          correctIndex: 1,
          explanation: 'Nitrogen is an unreactive antioxidant gas that prevents fats/oils from becoming rancid.',
        ),
        QuizQuestion(
          id: 4,
          question: 'In a redox reaction, Oxidation is defined as:',
          options: ['Gain of electrons or loss of oxygen', 'Loss of electrons or gain of oxygen', 'Only cooling of reactants', 'Formation of water only'],
          correctIndex: 1,
          explanation: 'OIL RIG: Oxidation Is Loss of electrons (or gain of oxygen / loss of hydrogen).',
        ),
        QuizQuestion(
          id: 5,
          question: 'What happens when quicklime (CaO) is added to water?',
          options: [
            'Endothermic decomposition occurs',
            'Exothermic combination forms slaked lime Ca(OH)₂',
            'No reaction takes place',
            'Hydrogen gas is released',
          ],
          correctIndex: 1,
          explanation: 'CaO + H₂O → Ca(OH)₂ + Heat is a vigorous exothermic combination reaction.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'science',
      keywords: ['light', 'reflection', 'refraction', 'mirror', 'lens', 'snell', 'optic'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'The focal length of a convex lens is +50 cm. What is its power?',
          options: ['+2 D', '-2 D', '+0.5 D', '+5 D'],
          correctIndex: 0,
          explanation: 'Power P = 1 / f(in metres) = 1 / 0.5 = +2 Dioptres (+2 D).',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which mirror always forms a virtual, erect, and diminished image regardless of object position?',
          options: ['Concave mirror', 'Convex mirror', 'Plane mirror', 'Parabolic mirror'],
          correctIndex: 1,
          explanation: 'Convex mirrors give a wide field of view with erect, diminished images — ideal as rear-view mirrors.',
        ),
        QuizQuestion(
          id: 3,
          question: 'What is the correct Mirror Formula connecting focal length f, image distance v, and object distance u?',
          options: ['1/f = 1/v - 1/u', '1/f = 1/v + 1/u', 'f = u + v', '1/f = u × v'],
          correctIndex: 1,
          explanation: 'Mirror formula is 1/f = 1/v + 1/u (whereas thin lens formula is 1/f = 1/v - 1/u).',
        ),
        QuizQuestion(
          id: 4,
          question: 'When a ray of light travels from optically rarer medium (air) to denser medium (glass), it bends:',
          options: ['Away from the normal', 'Towards the normal', 'Undeviated always', 'Back along the same path'],
          correctIndex: 1,
          explanation: 'Light slows down in a denser medium and bends towards the normal (RDT rule).',
        ),
        QuizQuestion(
          id: 5,
          question: 'Where should an object be placed in front of a convex lens to obtain a real image of the exact SAME size?',
          options: ['At Focus F', 'At 2F', 'Between F and Optical Centre', 'At Infinity'],
          correctIndex: 1,
          explanation: 'An object at 2F₁ forms a real, inverted, same-sized image at 2F₂ on the other side.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'science',
      keywords: ['electric', 'ohm', 'magnet', 'current', 'resistor', 'fleming', 'circuit'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'What is the SI unit of electrical resistance?',
          options: ['Volt (V)', 'Ampere (A)', 'Ohm (Ω)', 'Watt (W)'],
          correctIndex: 2,
          explanation: 'By Ohm\'s Law R = V / I, resistance is measured in Ohms (Ω).',
        ),
        QuizQuestion(
          id: 2,
          question: 'Three resistors of 6 Ω each are connected in parallel. What is their equivalent resistance?',
          options: ['18 Ω', '6 Ω', '2 Ω', '3 Ω'],
          correctIndex: 2,
          explanation: '1/R_eq = 1/6 + 1/6 + 1/6 = 3/6 = 1/2 ⇒ R_eq = 2 Ω.',
        ),
        QuizQuestion(
          id: 3,
          question: '1 kilowatt-hour (1 kWh), the commercial unit of electrical energy, equals:',
          options: ['3.6 × 10³ J', '3.6 × 10⁶ J', '1000 J', '360 J'],
          correctIndex: 1,
          explanation: '1 kWh = 1000 W × 3600 s = 3.6 × 10⁶ Joules.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which rule gives the direction of force on a current-carrying conductor placed in a magnetic field?',
          options: ['Right-Hand Thumb Rule', 'Fleming\'s Left-Hand Rule', 'Fleming\'s Right-Hand Rule', 'Snell\'s Law'],
          correctIndex: 1,
          explanation: 'Fleming\'s Left-Hand Rule relates Force (Thumb), Magnetic Field (Forefinger), and Current (Middle finger).',
        ),
        QuizQuestion(
          id: 5,
          question: 'Inside a long current-carrying solenoid, the magnetic field lines are:',
          options: ['Circular', 'Parallel straight lines (uniform field)', 'Randomly curved', 'Zero everywhere'],
          correctIndex: 1,
          explanation: 'Magnetic field inside a solenoid is uniform and represented by parallel, equidistant straight lines.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'science',
      keywords: ['life process', 'heredity', 'mendel', 'respir', 'nutrition', 'kidney', 'bio'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'The functional filtration unit of the human kidney is called:',
          options: ['Neuron', 'Nephron', 'Alveolus', 'Villus'],
          correctIndex: 1,
          explanation: 'Each kidney contains millions of nephrons that filter nitrogenous waste from blood.',
        ),
        QuizQuestion(
          id: 2,
          question: 'In plants, transport of food (sucrose) from leaves to other parts occurs through:',
          options: ['Xylem', 'Phloem', 'Stomata', 'Root hairs'],
          correctIndex: 1,
          explanation: 'Phloem performs translocation of food (bidirectional), while xylem transports water & minerals.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Breakdown of pyruvate to give CO₂, water, and energy (38 ATP) takes place in:',
          options: ['Cytoplasm', 'Mitochondria', 'Chloroplast', 'Nucleus'],
          correctIndex: 1,
          explanation: 'Aerobic respiration completes inside mitochondria, releasing high energy (ATP).',
        ),
        QuizQuestion(
          id: 4,
          question: 'In Mendel\'s monohybrid cross between pure tall (TT) and pure dwarf (tt) pea plants, the F₂ phenotypic ratio is:',
          options: ['1 : 1', '3 : 1', '9 : 3 : 3 : 1', '2 : 1'],
          correctIndex: 1,
          explanation: 'F₂ generation shows 3 Tall (TT, Tt, Tt) : 1 Dwarf (tt) → phenotypic ratio 3 : 1.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which part of the human brain maintains posture and equilibrium of the body?',
          options: ['Cerebrum', 'Cerebellum', 'Medulla', 'Hypothalamus'],
          correctIndex: 1,
          explanation: 'The cerebellum in the hindbrain coordinates balance, posture, and voluntary movement precision.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 10 — SOCIAL SCIENCE
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'social science',
      keywords: ['nationalism', 'gandhi', 'salt', 'dandi', 'non-cooperation', 'history'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Mahatma Gandhi launched the famous Salt March (Dandi March) in March 1930 from:',
          options: ['Champaran', 'Sabarmati Ashram', 'Chauri Chaura', 'Wardha'],
          correctIndex: 1,
          explanation: 'Gandhiji marched 240 miles from Sabarmati Ashram to Dandi with 78 volunteers to break the salt law.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Why did Gandhiji withdraw the Non-Cooperation Movement in February 1922?',
          options: [
            'British granted independence',
            'Violent Chauri Chaura incident in Gorakhpur',
            'World War I ended',
            'Rowlatt Act was repealed',
          ],
          correctIndex: 1,
          explanation: 'After protesters set fire to a police station at Chauri Chaura, Gandhiji called off the movement to uphold non-violence.',
        ),
        QuizQuestion(
          id: 3,
          question: 'The Poona Pact (September 1932) was signed between Mahatma Gandhi and:',
          options: ['Jawaharlal Nehru', 'Dr. B.R. Ambedkar', 'Subhas Chandra Bose', 'Lord Irwin'],
          correctIndex: 1,
          explanation: 'The Poona Pact gave reserved seats to the Depressed Classes within the general electorate.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Who authored the famous book "Hind Swaraj" (1909)?',
          options: ['Bal Gangadhar Tilak', 'Mahatma Gandhi', 'Rabindranath Tagore', 'Bankim Chandra'],
          correctIndex: 1,
          explanation: 'Gandhiji declared in Hind Swaraj that British rule survived only with Indian cooperation.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In which Congress session (December 1929) was the demand for "Purna Swaraj" formalised?',
          options: ['Calcutta Session', 'Nagpur Session', 'Lahore Session', 'Madras Session'],
          correctIndex: 2,
          explanation: 'Under Jawaharlal Nehru\'s presidency at Lahore (1929), 26 January 1930 was declared Independence Day.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'social science',
      keywords: ['resource', 'agriculture', 'mineral', 'soil', 'crop', 'geography'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Black soil (Regur soil) is ideal for cultivating which major Indian crop?',
          options: ['Tea', 'Cotton', 'Jute', 'Apple'],
          correctIndex: 1,
          explanation: 'Black soil of the Deccan trap holds moisture well and is famously known as black cotton soil.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which of the following is a Rabi crop sown in winter and harvested in spring?',
          options: ['Paddy (Rice)', 'Wheat', 'Jute', 'Cotton'],
          correctIndex: 1,
          explanation: 'Wheat, barley, peas, gram, and mustard are major Rabi crops in India.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which state in India is the largest producer of Bauxite (aluminium ore)?',
          options: ['Odisha', 'Punjab', 'Kerala', 'Assam'],
          correctIndex: 0,
          explanation: 'Odisha accounts for the largest share of India\'s bauxite reserves (Panchpatmali deposits in Koraput).',
        ),
        QuizQuestion(
          id: 4,
          question: 'The Rio de Janeiro Earth Summit (1992) adopted which global action plan for sustainable development?',
          options: ['Agenda 21', 'Kyoto Charter', 'Green Deal 50', 'Montreal Protocol'],
          correctIndex: 0,
          explanation: 'Agenda 21 aims at achieving global sustainable development by combating environmental damage & poverty.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which method helps prevent soil erosion on steep hill slopes?',
          options: ['Overgrazing', 'Terrace farming & contour ploughing', 'Deforestation', 'Slash and burn'],
          correctIndex: 1,
          explanation: 'Cutting steps (terraces) and ploughing along contour lines slow down water runoff on slopes.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'social science',
      keywords: ['power sharing', 'federal', 'decentral', 'coalition', 'civics', 'democra'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Horizontal distribution of power in a democracy shares power among:',
          options: [
            'Legislature, Executive, and Judiciary',
            'Central and State governments only',
            'Different political parties only',
            'Army and Police',
          ],
          correctIndex: 0,
          explanation: 'Horizontal power sharing creates a system of checks and balances among Legislature, Executive, and Judiciary.',
        ),
        QuizQuestion(
          id: 2,
          question: 'India is an example of which type of federation?',
          options: ['Coming together federation', 'Holding together federation', 'Unitary monarchy', 'Confederation'],
          correctIndex: 1,
          explanation: 'Like Spain and Belgium, India is a "holding together" federation where a large country divides power between Centre and States.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Subjects like Education, Forests, and Marriage fall under which list of the Indian Constitution?',
          options: ['Union List', 'State List', 'Concurrent List', 'Residuary List'],
          correctIndex: 2,
          explanation: 'Both Union and State governments can make laws on Concurrent List subjects (Union law prevails on conflict).',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which Constitutional Amendment (1992) made the third tier of democracy (Panchayati Raj) more powerful?',
          options: ['42nd Amendment', '73rd Amendment', '86th Amendment', '101st Amendment'],
          correctIndex: 1,
          explanation: 'The 73rd Amendment mandated regular local body elections and reserved seats for women & SC/ST/OBC.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In Belgium, the "Community Government" is elected by people belonging to:',
          options: ['One language community (Dutch, French, or German)', 'Only the capital Brussels', 'Only business owners', 'Only the Parliament'],
          correctIndex: 0,
          explanation: 'Belgium\'s Community Government handles cultural, educational, and language-related issues peacefully.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 10 — ENGLISH & HINDI & COMPUTER/IT
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'english',
      keywords: ['grammar', 'comprehension', 'tense', 'modal', 'reported', 'unseen'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Choose the correct reported speech: He said, "I am revising for my boards."',
          options: [
            'He said that he is revising for his boards.',
            'He said that he was revising for his boards.',
            'He told that I was revising for his boards.',
            'He said he revised for his boards.',
          ],
          correctIndex: 1,
          explanation: 'Present continuous ("am revising") shifts to past continuous ("was revising") in indirect speech.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Choose the correct verb: "Neither the teacher nor the students ___ present today."',
          options: ['was', 'is', 'were', 'has been'],
          correctIndex: 2,
          explanation: 'With "neither...nor", the verb agrees with the nearer subject ("students" → plural → "were").',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which modal verb expresses a strong moral obligation?',
          options: ['might', 'ought to', 'could', 'may'],
          correctIndex: 1,
          explanation: '"Ought to" conveys moral duty or strong ethical obligation.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Select the correct tense: "By the time we reached the station, the train ___."',
          options: ['leaves', 'had left', 'will leave', 'is leaving'],
          correctIndex: 1,
          explanation: 'Past perfect ("had left") is used for the earlier of two completed past actions.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Fill in the determiner: "There is ___ milk left in the jug, just enough for one cup."',
          options: ['a little', 'few', 'many', 'several'],
          correctIndex: 0,
          explanation: 'Milk is uncountable; "a little" denotes a small positive quantity.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'english',
      keywords: ['first flight', 'footprint', 'prose', 'poetry', 'letter', 'lencho', 'mandela', 'literature'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In "A Letter to God", what did Lencho compare the large raindrops to?',
          options: ['Silver pearls', 'Ten-cent coins', 'Diamonds', 'White crystals'],
          correctIndex: 1,
          explanation: 'Lencho called big raindrops ten-cent pieces because rain promised a rich harvest.',
        ),
        QuizQuestion(
          id: 2,
          question: 'In Nelson Mandela\'s "Long Walk to Freedom", courage means:',
          options: ['Complete absence of fear', 'Triumph over fear', 'Ignoring danger', 'Fighting alone'],
          correctIndex: 1,
          explanation: 'Mandela says the brave man is not he who does not feel afraid, but he who conquers that fear.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Identify the poetic device in Carl Sandburg\'s line: "The fog comes on little cat feet."',
          options: ['Simile', 'Metaphor', 'Oxymoron', 'Alliteration'],
          correctIndex: 1,
          explanation: 'Fog is directly compared to a silent cat without "like" or "as" — an extended metaphor.',
        ),
        QuizQuestion(
          id: 4,
          question: 'In "Footprints Without Feet", why did Griffin become invisible?',
          options: ['He wore a magic cloak', 'He swallowed rare drugs he discovered', 'A lightning bolt hit him', 'He entered a mirror'],
          correctIndex: 1,
          explanation: 'Griffin was a brilliant but lawless scientist who discovered drugs making his body transparent as glass.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In a formal Letter to the Editor, where does the Subject line appear?',
          options: ['After the signature', 'Between Receiver\'s address and Salutation (or right after Salutation)', 'At the very top before Sender\'s address', 'Inside the P.S.'],
          correctIndex: 1,
          explanation: 'CBSE formal letter format places Sender\'s address → Date → Receiver\'s address → Subject → Salutation.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'hindi',
      keywords: ['kshitij', 'kritika', 'sahitya', 'vyakaran', 'kavya', 'samas', 'vachya'],
      questions: [
        QuizQuestion(
          id: 1,
          question: '"नीलकंठ" शब्द में कौन-सा समास है?',
          options: ['द्वंद्व समास', 'बहुव्रीहि समास', 'अव्ययीभाव समास', 'द्विगु समास'],
          correctIndex: 1,
          explanation: 'नीला है कंठ जिसका अर्थात् शिव — जब तीसरा अर्थ प्रधान हो तो बहुव्रीहि समास होता है।',
        ),
        QuizQuestion(
          id: 2,
          question: 'रचना के आधार पर वाक्य के कितने भेद होते हैं?',
          options: ['दो', 'तीन', 'चार', 'पाँच'],
          correctIndex: 1,
          explanation: 'रचना के आधार पर तीन भेद हैं: सरल वाक्य, संयुक्त वाक्य और मिश्र वाक्य।',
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
          question: '"मुझसे चला नहीं जाता" — यह वाक्य किस वाच्य का उदाहरण है?',
          options: ['कर्तृवाच्य', 'कर्मवाच्य', 'भाववाच्य', 'मिश्र वाच्य'],
          correctIndex: 2,
          explanation: 'जहाँ क्रिया अकर्मक हो और असमर्थता/भाव की प्रधानता हो, वहाँ भाववाच्य होता है।',
        ),
        QuizQuestion(
          id: 5,
          question: '"नेताजी का चश्मा" पाठ के लेखक कौन हैं?',
          options: ['रामवृक्ष बेनीपुरी', 'स्वयं प्रकाश', 'यशपाल', 'मन्नू भंडारी'],
          correctIndex: 1,
          explanation: '"नेताजी का चश्मा" कहानी स्वयं प्रकाश जी ने लिखी है।',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'computer science',
      keywords: ['html', 'css', 'web', 'cyber', 'network', 'computer'],
      questions: [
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
          options: ['Hyper Text Transfer Protocol', 'High Tech Transmission Program', 'Hyperlink Text Tracking Process', 'Host Transfer Text Protocol'],
          correctIndex: 0,
          explanation: 'HTTP governs request-response communication between web browsers and servers.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which CSS property sets the text color of an HTML element?',
          options: ['font-color', 'text-style', 'color', 'foreground'],
          correctIndex: 2,
          explanation: 'The CSS "color" property sets foreground text color.',
        ),
        QuizQuestion(
          id: 4,
          question: 'In HTML tables, which tag defines a table row?',
          options: ['<td>', '<th>', '<tr>', '<row>'],
          correctIndex: 2,
          explanation: '<tr> defines a row, <th> header cell, and <td> standard data cell.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which practice best protects an online account from unauthorized login?',
          options: ['Sharing OTPs', 'Reusing one password', 'Enabling Two-Factor Authentication (2FA)', 'Opening unknown links'],
          correctIndex: 2,
          explanation: '2FA adds a dynamic second verification layer beyond passwords.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 10,
      subjectKey: 'information technology',
      keywords: ['rdbms', 'sql', 'spreadsheet', 'database', 'mail merge', 'information'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In an RDBMS table, a column that uniquely identifies every record is called:',
          options: ['Foreign Key', 'Primary Key', 'Duplicate Key', 'Index Row'],
          correctIndex: 1,
          explanation: 'A Primary Key uniquely identifies each record and cannot contain NULL or duplicate values.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which SQL command retrieves rows from a database table?',
          options: ['INSERT', 'UPDATE', 'SELECT', 'DELETE'],
          correctIndex: 2,
          explanation: 'SELECT queries and displays data from one or more tables.',
        ),
        QuizQuestion(
          id: 3,
          question: 'In a Spreadsheet, every formula must start with which symbol?',
          options: ['#', '@', '=', '\$'],
          correctIndex: 2,
          explanation: 'Spreadsheet formulas always begin with "=", e.g., =SUM(A1:A10).',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which word-processor feature generates personalized letters for many recipients automatically?',
          options: ['Macro', 'Mail Merge', 'Footer', 'Watermark'],
          correctIndex: 1,
          explanation: 'Mail Merge combines a main document template with a structured recipient list.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which keyboard shortcut saves the current file in office applications?',
          options: ['Ctrl + P', 'Ctrl + S', 'Ctrl + X', 'Ctrl + Z'],
          correctIndex: 1,
          explanation: 'Ctrl + S saves changes immediately.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 12 — MATHEMATICS
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'mathematics',
      keywords: ['relation', 'function', 'matric', 'matrix', 'determinant', 'inverse', 'adjoint'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'If A is a square matrix of order 3 and |A| = 5, what is |2A|?',
          options: ['10', '20', '40', '80'],
          correctIndex: 2,
          explanation: 'For an n × n matrix, |kA| = kⁿ|A|. Here |2A| = 2³ × 5 = 40.',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the principal value of sin⁻¹(1/2)?',
          options: ['π / 6', 'π / 4', 'π / 3', 'π / 2'],
          correctIndex: 0,
          explanation: 'sin(π/6) = 1/2 and π/6 lies in the principal branch [-π/2, π/2].',
        ),
        QuizQuestion(
          id: 3,
          question: 'A relation R on set A is an Equivalence Relation if it is:',
          options: [
            'Reflexive and symmetric only',
            'Reflexive, symmetric, and transitive',
            'Only transitive',
            'Antisymmetric only',
          ],
          correctIndex: 1,
          explanation: 'An equivalence relation satisfies Reflexivity, Symmetry, and Transitivity.',
        ),
        QuizQuestion(
          id: 4,
          question: 'For a non-singular square matrix A of order 3 with |A| = 4, what is |adj(A)|?',
          options: ['4', '16', '64', '12'],
          correctIndex: 1,
          explanation: '|adj(A)| = |A|ⁿ⁻¹ = 4³⁻¹ = 4² = 16.',
        ),
        QuizQuestion(
          id: 5,
          question: 'If a square matrix A satisfies Aᵀ = -A, then A is called a:',
          options: ['Symmetric matrix', 'Skew-symmetric matrix', 'Identity matrix', 'Singular matrix'],
          correctIndex: 1,
          explanation: 'A skew-symmetric matrix obeys Aᵀ = -A and always has zeros on its main diagonal.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'mathematics',
      keywords: ['calculus', 'continuity', 'differentiat', 'integral', 'maxima', 'minima', 'differential'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'What is the derivative of sin(x²) with respect to x?',
          options: ['cos(x²)', '2x cos(x²)', '-2x cos(x²)', 'x² cos(x)'],
          correctIndex: 1,
          explanation: 'By Chain Rule: d/dx [sin(x²)] = cos(x²) · 2x = 2x cos(x²).',
        ),
        QuizQuestion(
          id: 2,
          question: 'Evaluate the indefinite integral ∫ (1 / x) dx:',
          options: ['x²/2 + C', 'log|x| + C', '-1/x² + C', 'eˣ + C'],
          correctIndex: 1,
          explanation: 'Since d/dx (log|x|) = 1/x, ∫ (1/x) dx = log|x| + C.',
        ),
        QuizQuestion(
          id: 3,
          question: 'What is the value of ∫ eˣ (sin x + cos x) dx?',
          options: ['eˣ sin x + C', 'eˣ cos x + C', '-eˣ sin x + C', 'eˣ tan x + C'],
          correctIndex: 0,
          explanation: 'Using ∫ eˣ [f(x) + f\'(x)] dx = eˣ f(x) + C with f(x) = sin x, f\'(x) = cos x.',
        ),
        QuizQuestion(
          id: 4,
          question: 'What is the order of the differential equation (d²y/dx²)³ + (dy/dx)⁴ + y = 0?',
          options: ['1', '2', '3', '4'],
          correctIndex: 1,
          explanation: 'Order is the highest derivative present in the equation, which is d²y/dx² → Order 2.',
        ),
        QuizQuestion(
          id: 5,
          question: 'At a local maximum point x = c of a twice-differentiable function f(x), we have f\'(c) = 0 and:',
          options: ['f\'\'(c) > 0', 'f\'\'(c) < 0', 'f\'\'(c) = 1', 'f(c) = 0'],
          correctIndex: 1,
          explanation: 'Second Derivative Test: f\'(c) = 0 and f\'\'(c) < 0 indicates a local maximum.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'mathematics',
      keywords: ['vector', '3d', 'geometry', 'dot', 'cross', 'direction cosine', 'skew'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'If two non-zero vectors a and b are perpendicular, their dot product a · b equals:',
          options: ['1', '-1', '0', '|a||b|'],
          correctIndex: 2,
          explanation: 'a · b = |a||b| cos 90° = 0.',
        ),
        QuizQuestion(
          id: 2,
          question: 'If l, m, n are direction cosines of a line in 3D space, then l² + m² + n² equals:',
          options: ['0', '1', '2', '3'],
          correctIndex: 1,
          explanation: 'The sum of squares of direction cosines of any line is always 1.',
        ),
        QuizQuestion(
          id: 3,
          question: 'What is the magnitude of vector a = 2î - 3ĵ + 6k̂?',
          options: ['5', '7', '11', '√11'],
          correctIndex: 1,
          explanation: '|a| = √(2² + (-3)² + 6²) = √(4 + 9 + 36) = √49 = 7.',
        ),
        QuizQuestion(
          id: 4,
          question: 'The area of a parallelogram whose adjacent sides are vectors a and b is given by:',
          options: ['|a · b|', '|a × b|', '(1/2)|a × b|', '|a + b|'],
          correctIndex: 1,
          explanation: 'Magnitude of cross product |a × b| equals the area of the parallelogram.',
        ),
        QuizQuestion(
          id: 5,
          question: 'The direction cosines of the x-axis are:',
          options: ['(1, 0, 0)', '(0, 1, 0)', '(0, 0, 1)', '(1, 1, 1)'],
          correctIndex: 0,
          explanation: 'The x-axis makes angles 0°, 90°, 90° with axes → (cos 0°, cos 90°, cos 90°) = (1, 0, 0).',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'mathematics',
      keywords: ['probab', 'bayes', 'linear programming', 'lpp', 'random variable'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'If P(A) = 0.6, P(B) = 0.5 and A, B are independent events, what is P(A ∩ B)?',
          options: ['0.11', '0.30', '0.80', '1.10'],
          correctIndex: 1,
          explanation: 'For independent events, P(A ∩ B) = P(A) × P(B) = 0.6 × 0.5 = 0.30.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Conditional probability P(A | B) is defined (for P(B) > 0) as:',
          options: ['P(A ∩ B) / P(B)', 'P(A ∪ B) / P(B)', 'P(A) × P(B)', 'P(A ∩ B) / P(A)'],
          correctIndex: 0,
          explanation: 'P(A | B) = P(A ∩ B) / P(B) gives probability of A given B has occurred.',
        ),
        QuizQuestion(
          id: 3,
          question: 'In a Linear Programming Problem (LPP), the optimal value of the objective function Z = ax + by occurs at:',
          options: ['Center of feasible region', 'Corner points (vertices) of the feasible region', 'Origin always', 'Outside the feasible region'],
          correctIndex: 1,
          explanation: 'By the Corner Point Theorem, max/min of Z on a bounded feasible region lies at a vertex.',
        ),
        QuizQuestion(
          id: 4,
          question: 'If P(A) = 0.4, P(B) = 0.8 and P(B | A) = 0.6, find P(A ∩ B):',
          options: ['0.24', '0.48', '0.32', '0.20'],
          correctIndex: 0,
          explanation: 'P(A ∩ B) = P(A) × P(B | A) = 0.4 × 0.6 = 0.24.',
        ),
        QuizQuestion(
          id: 5,
          question: 'For a valid probability distribution of a discrete random variable X, the sum Σ P(xᵢ) must equal:',
          options: ['0', '0.5', '1', 'Infinity'],
          correctIndex: 2,
          explanation: 'All probabilities are non-negative and must sum to exactly 1.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 12 — PHYSICS
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'physics',
      keywords: ['charge', 'field', 'gauss', 'coulomb', 'electrostat', 'dipole'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'According to Gauss\'s Law, total electric flux through a closed surface enclosing charge q is:',
          options: ['q · ε₀', 'q / ε₀', 'ε₀ / q', 'q / (4πε₀)'],
          correctIndex: 1,
          explanation: 'Gauss\'s Law: Φ = ∮ E · dA = q_enclosed / ε₀.',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the SI unit of Electric Dipole Moment (p = q × 2a)?',
          options: ['C / m', 'C · m', 'N / C', 'V · m'],
          correctIndex: 1,
          explanation: 'Dipole moment = Charge × separation → Coulomb-metre (C · m).',
        ),
        QuizQuestion(
          id: 3,
          question: 'The electric field inside a hollow uniformly charged spherical conductor in electrostatic equilibrium is:',
          options: ['Constant non-zero', 'Zero', 'Infinite', 'Proportional to r'],
          correctIndex: 1,
          explanation: 'Enclosed charge inside the cavity is zero, so by Gauss\'s Law E = 0 inside.',
        ),
        QuizQuestion(
          id: 4,
          question: 'If the distance between two point charges is doubled, the electrostatic Coulomb force becomes:',
          options: ['Double', 'Half', 'One-fourth', 'Four times'],
          correctIndex: 2,
          explanation: 'By Coulomb\'s inverse square law F ∝ 1/r², doubling r makes F one-fourth.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Torque acting on an electric dipole p in a uniform electric field E is:',
          options: ['p · E', 'p × E (pE sin θ)', 'pE cos θ', 'p / E'],
          correctIndex: 1,
          explanation: 'τ = p × E, which is maximum (pE) when θ = 90°.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'physics',
      keywords: ['current', 'magnet', 'kirchhoff', 'wheatstone', 'biot', 'ampere', 'lenz', 'emi'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Kirchhoff\'s Junction Rule (KCL) is based on the law of conservation of:',
          options: ['Energy', 'Charge', 'Momentum', 'Mass'],
          correctIndex: 1,
          explanation: 'Sum of currents entering a junction equals sum leaving — conservation of electric charge.',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the SI unit of magnetic flux?',
          options: ['Tesla (T)', 'Weber (Wb)', 'Henry (H)', 'Farad (F)'],
          correctIndex: 1,
          explanation: 'Magnetic flux Φ = B · A has SI unit Weber (Wb) = T · m².',
        ),
        QuizQuestion(
          id: 3,
          question: 'In a balanced Wheatstone Bridge with resistors P, Q, R, S, the balance condition is:',
          options: ['P + Q = R + S', 'P / Q = R / S', 'P × Q = R × S', 'P - Q = R - S'],
          correctIndex: 1,
          explanation: 'Zero galvanometer deflection occurs when P/Q = R/S.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Lenz\'s Law is a direct consequence of the conservation of:',
          options: ['Charge', 'Linear momentum', 'Energy', 'Angular momentum'],
          correctIndex: 2,
          explanation: 'Induced EMF opposes the change producing it so mechanical work converts to electrical energy.',
        ),
        QuizQuestion(
          id: 5,
          question: 'A charged particle moving parallel to a uniform magnetic field experiences a magnetic Lorentz force of:',
          options: ['qvB', 'Zero', 'qE', 'qvB/2'],
          correctIndex: 1,
          explanation: 'F = qvB sin θ. When parallel, θ = 0° ⇒ sin 0° = 0 ⇒ F = 0.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'physics',
      keywords: ['optic', 'wave', 'ray', 'young', 'slit', 'diffraction', 'lens maker', 'interference'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In Young\'s Double Slit Experiment, if slit separation d is halved, the fringe width β becomes:',
          options: ['Half', 'Double', 'Four times', 'Unchanged'],
          correctIndex: 1,
          explanation: 'Fringe width β = λD / d. Halving d doubles β.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Total Internal Reflection (TIR) occurs when light travels from denser to rarer medium and angle of incidence i is:',
          options: ['Less than critical angle', 'Equal to 0°', 'Greater than critical angle (i > i_c)', 'Always 45°'],
          correctIndex: 2,
          explanation: 'Optical fibres work on TIR when light hits denser-rarer interface at i > i_c.',
        ),
        QuizQuestion(
          id: 3,
          question: 'The phenomenon of bending of light around corners of small obstacles is called:',
          options: ['Polarisation', 'Diffraction', 'Dispersion', 'Refraction'],
          correctIndex: 1,
          explanation: 'Diffraction occurs when obstacle/aperture size is comparable to wavelength λ.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Two coherent light sources must have:',
          options: ['Different frequencies', 'Same frequency and constant phase difference', 'Different wavelengths', 'Random phase'],
          correctIndex: 1,
          explanation: 'Sustained interference requires coherent waves of same frequency and constant phase difference.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In a compound microscope, the final image formed at near point is:',
          options: ['Real and erect', 'Virtual and inverted', 'Real and diminished', 'Virtual and diminished'],
          correctIndex: 1,
          explanation: 'The objective forms a real inverted image which the eyepiece magnifies into a virtual inverted image.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'physics',
      keywords: ['dual nature', 'atom', 'bohr', 'semiconductor', 'diode', 'rectifier', 'photoelectric'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In a p-n junction diode under forward bias, the width of the depletion layer:',
          options: ['Increases', 'Decreases', 'Becomes infinite', 'Remains constant'],
          correctIndex: 1,
          explanation: 'Forward bias opposes the barrier potential, narrowing the depletion region.',
        ),
        QuizQuestion(
          id: 2,
          question: 'According to Einstein\'s photoelectric equation, maximum kinetic energy of photoelectrons depends on:',
          options: ['Light intensity only', 'Frequency of light and work function', 'Area of metal plate', 'Exposure duration'],
          correctIndex: 1,
          explanation: 'K_max = hν - φ₀ increases linearly with frequency ν above threshold ν₀.',
        ),
        QuizQuestion(
          id: 3,
          question: 'The de Broglie wavelength λ of a particle with momentum p is:',
          options: ['λ = h × p', 'λ = h / p', 'λ = p / h', 'λ = h / p²'],
          correctIndex: 1,
          explanation: 'de Broglie relation: λ = h / p = h / (mv).',
        ),
        QuizQuestion(
          id: 4,
          question: 'Doping pure silicon with a pentavalent impurity (like Phosphorus or Arsenic) produces:',
          options: ['p-type semiconductor', 'n-type semiconductor', 'Insulator', 'Superconductor'],
          correctIndex: 1,
          explanation: 'Pentavalent donor atoms provide extra free electrons → n-type semiconductor.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In Bohr\'s model of the hydrogen atom, the angular momentum of an electron in the nth orbit is:',
          options: ['n · h / (2π)', 'n² · h', 'h / (2πn)', '2πnh'],
          correctIndex: 0,
          explanation: 'Bohr\'s quantisation postulate: L = mvr = nh / (2π).',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 12 — CHEMISTRY
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'chemistry',
      keywords: ['solution', 'electrochem', 'raoult', 'colligative', 'nernst', 'kohlrausch', 'osmotic'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Which of the following is a colligative property of a dilute solution?',
          options: ['Surface tension', 'Viscosity', 'Osmotic pressure', 'Refractive index'],
          correctIndex: 2,
          explanation: 'Colligative properties (RLVP, ΔTb, ΔTf, π) depend solely on solute particle count.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Molarity (M) is defined as moles of solute dissolved per:',
          options: ['Kilogram of solvent', 'Litre of solution', '100 g of solution', 'Mole of solvent'],
          correctIndex: 1,
          explanation: 'Molarity M = moles of solute / Volume of solution in litres (temperature-dependent).',
        ),
        QuizQuestion(
          id: 3,
          question: 'In a galvanic cell, oxidation always occurs at the:',
          options: ['Cathode', 'Anode', 'Salt bridge', 'Voltmeter'],
          correctIndex: 1,
          explanation: 'LOAN rule: Left Oxidation Anode Negative (in an electrochemical/galvanic cell).',
        ),
        QuizQuestion(
          id: 4,
          question: 'According to Kohlrausch\'s Law, limiting molar conductivity of an electrolyte equals:',
          options: [
            'Product of ionic conductivities',
            'Sum of limiting ionic conductivities of its cation and anion',
            'Difference of cell potentials',
            'Zero at infinite dilution',
          ],
          correctIndex: 1,
          explanation: 'Λ°ₘ = ν₊λ°₊ + ν₋λ°₋ (independent migration of ions at infinite dilution).',
        ),
        QuizQuestion(
          id: 5,
          question: 'For an ideal solution obeying Raoult\'s Law, ΔH_mix and ΔV_mix are:',
          options: ['Both positive', 'Both negative', 'Both zero', 'Infinite'],
          correctIndex: 2,
          explanation: 'Ideal solutions have identical A-A, B-B, and A-B interactions, so ΔH_mix = 0 and ΔV_mix = 0.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'chemistry',
      keywords: ['kinetic', 'coordination', 'rate', 'iupac', 'crystal field', 'ligand', 'first order'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'For a first-order reaction, the half-life t₁/₂ is:',
          options: ['Proportional to [R]₀', 'Independent of initial concentration [R]₀', 'Inversely proportional to [R]₀', 'Zero'],
          correctIndex: 1,
          explanation: 'For first order, t₁/₂ = 0.693 / k (constant, independent of [R]₀).',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the oxidation state of Iron (Fe) in K₄[Fe(CN)₆]?',
          options: ['+2', '+3', '+4', '0'],
          correctIndex: 0,
          explanation: '4(+1) + x + 6(-1) = 0 ⇒ x = +2.',
        ),
        QuizQuestion(
          id: 3,
          question: 'What is the SI unit of the rate constant k for a first-order reaction?',
          options: ['mol L⁻¹ s⁻¹', 's⁻¹', 'L mol⁻¹ s⁻¹', 'mol² s⁻¹'],
          correctIndex: 1,
          explanation: 'Rate = k[A]¹ ⇒ k = (mol L⁻¹ s⁻¹)/(mol L⁻¹) = s⁻¹.',
        ),
        QuizQuestion(
          id: 4,
          question: 'EDTA⁴⁻ (Ethylenediaminetetraacetate ion) is an example of a:',
          options: ['Unidentate ligand', 'Bidentate ligand', 'Hexadentate ligand', 'Ambidentate ligand'],
          correctIndex: 2,
          explanation: 'EDTA⁴⁻ binds via 2 Nitrogen and 4 Oxygen donor atoms (hexadentate chelating ligand).',
        ),
        QuizQuestion(
          id: 5,
          question: 'A catalyst increases the rate of a chemical reaction by:',
          options: ['Increasing enthalpy ΔH', 'Providing an alternate path with lower activation energy Eₐ', 'Shifting equilibrium constant K', 'Increasing temperature'],
          correctIndex: 1,
          explanation: 'A catalyst lowers activation energy Eₐ without altering ΔG or equilibrium position.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'chemistry',
      keywords: ['aldehyde', 'ketone', 'carboxylic', 'aldol', 'cannizzaro', 'organic', 'tollen', 'amine', 'halo'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Which reagent distinguishes aldehydes from ketones by forming a bright silver mirror?',
          options: ['Lucas reagent', 'Tollen\'s reagent', 'Grignard reagent', 'Hinsberg reagent'],
          correctIndex: 1,
          explanation: 'Aldehydes reduce ammoniacal AgNO₃ (Tollen\'s reagent) to metallic silver.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Aldol condensation occurs in aldehydes or ketones that possess at least one:',
          options: ['Benzene ring', 'α-hydrogen atom', 'Nitro group', 'Halogen atom'],
          correctIndex: 1,
          explanation: 'Acidic α-hydrogen allows enolate formation required for Aldol condensation.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which aldehyde undergoes the Cannizzaro reaction on heating with concentrated NaOH?',
          options: ['Acetaldehyde (CH₃CHO)', 'Formaldehyde (HCHO)', 'Propanal', 'Acetone'],
          correctIndex: 1,
          explanation: 'Aldehydes WITHOUT α-hydrogen (like HCHO and C₆H₅CHO) undergo Cannizzaro disproportionation.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Why are carboxylic acids stronger acids than phenols?',
          options: [
            'Carboxylate ion is stabilized by two equivalent resonance structures with negative charge on electronegative O',
            'Phenol has no OH group',
            'Carboxylic acids are heavier',
            'Phenols do not dissolve in water',
          ],
          correctIndex: 0,
          explanation: 'Equivalent resonance structures in RCOO⁻ delocalize negative charge over two oxygen atoms.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Rosenmund reduction converts an acyl chloride (R-COCl) into an aldehyde using:',
          options: ['LiAlH₄', 'H₂ / Pd-BaSO₄', 'KMnO₄', 'NaOH / CaO'],
          correctIndex: 1,
          explanation: 'Hydrogenation over Lindlar/poisoned Pd-BaSO₄ stops reduction cleanly at the aldehyde stage.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 12 — BIOLOGY
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'biology',
      keywords: ['molecular', 'inheritance', 'dna', 'rna', 'transcription', 'operon', 'genetic', 'replication'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Which enzyme synthesizes the new DNA strand in the 5\'→3\' direction during DNA replication?',
          options: ['RNA Polymerase', 'DNA Polymerase', 'DNA Ligase', 'Helicase'],
          correctIndex: 1,
          explanation: 'DNA-dependent DNA polymerase catalyses deoxynucleotide polymerization strictly 5\'→3\'.',
        ),
        QuizQuestion(
          id: 2,
          question: 'In the Lac Operon of E. coli, which molecule acts as the inducer that switches the operon ON?',
          options: ['Glucose', 'Lactose (Allolactose)', 'Tryptophan', 'RNA Primer'],
          correctIndex: 1,
          explanation: 'Lactose binds to and inactivates the repressor protein, allowing transcription of lac genes.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which codon acts as the universal start codon and codes for Methionine?',
          options: ['UAA', 'UAG', 'AUG', 'UGA'],
          correctIndex: 2,
          explanation: 'AUG initiates translation (Methionine), whereas UAA, UAG, UGA are stop codons.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Meselson and Stahl proved that DNA replication is semi-conservative using which heavy isotope?',
          options: ['¹⁴C', '¹⁵N', '³²P', '³⁵S'],
          correctIndex: 1,
          explanation: 'They grew E. coli in ¹⁵NH₄Cl medium and separated hybrid DNA by CsCl density gradient.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which nitrogenous base is found in RNA instead of Thymine?',
          options: ['Adenine', 'Guanine', 'Uracil', 'Cytosine'],
          correctIndex: 2,
          explanation: 'RNA contains Uracil (U) in place of Thymine (5-methyl uracil).',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'biology',
      keywords: ['biotech', 'pcr', 'gel', 'recombinant', 'bt', 'gene therapy', 'plasmid', 'restriction'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Restriction endonucleases used in recombinant DNA technology are popularly known as:',
          options: ['Molecular glue', 'Molecular scissors', 'Cloning hosts', 'Ribozymes'],
          correctIndex: 1,
          explanation: 'Restriction enzymes recognize specific palindromic sequences and cut DNA precisely.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which thermostable DNA polymerase is used in PCR (Polymerase Chain Reaction)?',
          options: ['EcoRI', 'Taq Polymerase', 'Ligase', 'Reverse Transcriptase'],
          correctIndex: 1,
          explanation: 'Taq polymerase (from Thermus aquaticus) stays active at high denaturation temperatures (~94°C).',
        ),
        QuizQuestion(
          id: 3,
          question: 'In Agarose Gel Electrophoresis, DNA fragments move towards which electrode?',
          options: ['Negative cathode', 'Positive anode', 'Do not move', 'Neutral center'],
          correctIndex: 1,
          explanation: 'DNA is negatively charged due to phosphate groups, so it migrates towards the positive anode.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Bt Cotton contains a cry gene from Bacillus thuringiensis that provides resistance against:',
          options: ['Fungi', 'Cotton bollworms', 'Viruses', 'Weeds'],
          correctIndex: 1,
          explanation: 'Cry proteins (cryIAc, cryIIAb) kill lepidopteran cotton bollworms in their alkaline gut.',
        ),
        QuizQuestion(
          id: 5,
          question: 'The first clinical gene therapy (1990) was given to a 4-year-old girl suffering from:',
          options: ['Diabetes', 'ADA (Adenosine Deaminase) deficiency', 'Malaria', 'Haemophilia'],
          correctIndex: 1,
          explanation: 'ADA enzyme is crucial for immune system function; functional ADA cDNA was introduced into lymphocytes.',
        ),
      ],
    ),

    // ══════════════════════════════════════════════════════════════
    // CLASS 12 — COMMERCE, HUMANITIES, ENGLISH & CS
    // ══════════════════════════════════════════════════════════════
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'accountancy',
      keywords: ['partnership', 'goodwill', 'revaluation', 'admission', 'retirement', 'profit sharing'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In the absence of a Partnership Deed, interest on a partner\'s loan to the firm is allowed at:',
          options: ['0%', '6% p.a.', '10% p.a.', '12% p.a.'],
          correctIndex: 1,
          explanation: 'Indian Partnership Act 1932 allows 6% p.a. interest on partner\'s loan.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Revaluation Account prepared on admission/retirement of a partner is a:',
          options: ['Real Account', 'Personal Account', 'Nominal Account', 'Suspense Account'],
          correctIndex: 2,
          explanation: 'Revaluation Account records gains/losses on revaluing assets & liabilities → Nominal Account.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Sacrificing Ratio is calculated as:',
          options: ['New Ratio - Old Ratio', 'Old Ratio - New Ratio', 'Old Ratio + New Ratio', 'Gaining Ratio × 2'],
          correctIndex: 1,
          explanation: 'Sacrificing Ratio = Old Share - New Share, used to distribute incoming partner\'s goodwill.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Super Profit is equal to:',
          options: ['Average Profit + Normal Profit', 'Average Profit - Normal Profit', 'Capital × Rate', 'Total Assets - Liabilities'],
          correctIndex: 1,
          explanation: 'Super Profit = Actual/Average Profit minus Normal Profit.',
        ),
        QuizQuestion(
          id: 5,
          question: 'In the absence of a Partnership Deed, profits and losses are shared:',
          options: ['In capital ratio', 'Equally', 'By age', '2 : 1'],
          correctIndex: 1,
          explanation: 'Without an explicit deed, partners share profits and losses equally.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'accountancy',
      keywords: ['company', 'share', 'forfeiture', 'cash flow', 'ratio', 'debenture'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In a Cash Flow Statement (AS-3), issue of equity shares for cash is classified under:',
          options: ['Operating Activities', 'Investing Activities', 'Financing Activities', 'Cash Equivalents'],
          correctIndex: 2,
          explanation: 'Raising share capital changes capital structure → Financing Activity.',
        ),
        QuizQuestion(
          id: 2,
          question: 'What is the ideal benchmark for Current Ratio (Current Assets / Current Liabilities)?',
          options: ['1 : 1', '2 : 1', '3 : 1', '1 : 2'],
          correctIndex: 1,
          explanation: 'A Current Ratio of 2 : 1 indicates comfortable short-term liquidity.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Purchase of machinery for cash appears in Cash Flow Statement under:',
          options: ['Operating Activities', 'Investing Activities', 'Financing Activities', 'Non-cash items'],
          correctIndex: 1,
          explanation: 'Buying/selling long-term fixed assets is an Investing Activity.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Gain on reissue of forfeited shares is transferred to:',
          options: ['General Reserve', 'Capital Reserve', 'Securities Premium', 'Profit & Loss A/c'],
          correctIndex: 1,
          explanation: 'Profit on reissue of forfeited shares is a capital gain transferred to Capital Reserve.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Quick Ratio excludes which current assets from Current Assets?',
          options: ['Cash and Bank', 'Inventory and Prepaid Expenses', 'Trade Receivables', 'Marketable Securities'],
          correctIndex: 1,
          explanation: 'Liquid Assets = Current Assets - Inventory - Prepaid Expenses.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'business studies',
      keywords: ['management', 'fayol', 'taylor', 'marketing', '4p', 'business'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Who is known as the Father of Scientific Management?',
          options: ['Henri Fayol', 'F.W. Taylor', 'Peter Drucker', 'Abraham Maslow'],
          correctIndex: 1,
          explanation: 'F.W. Taylor pioneered Scientific Management (Time Study, Motion Study, Functional Foremanship).',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which principle of Henri Fayol states an employee should receive orders from only one boss?',
          options: ['Unity of Direction', 'Unity of Command', 'Scalar Chain', 'Espirit de Corps'],
          correctIndex: 1,
          explanation: 'Unity of Command avoids confusion and dual subordination.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which of the following is NOT one of the 4 Ps of Marketing Mix?',
          options: ['Product', 'Price', 'Place', 'Profit'],
          correctIndex: 3,
          explanation: 'The 4 Ps are Product, Price, Place, and Promotion.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which regulatory body protects investors and regulates stock exchanges in India?',
          options: ['RBI', 'SEBI', 'IRDAI', 'TRAI'],
          correctIndex: 1,
          explanation: 'SEBI regulates securities markets and prohibits insider trading.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Which function of management compares actual performance with planned standards?',
          options: ['Planning', 'Organising', 'Directing', 'Controlling'],
          correctIndex: 3,
          explanation: 'Controlling measures performance, finds deviations, and takes corrective action.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'economics',
      keywords: ['national income', 'gdp', 'gnp', 'money', 'banking', 'rbi', 'multiplier', 'economics'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'National Income is formally defined as:',
          options: ['GDP at MP', 'NNP at FC', 'GNP at MP', 'NDP at MP'],
          correctIndex: 1,
          explanation: 'National Income = Net National Product at Factor Cost (NNP_FC).',
        ),
        QuizQuestion(
          id: 2,
          question: 'If Marginal Propensity to Consume (MPC) = 0.8, the Investment Multiplier (k) equals:',
          options: ['2', '4', '5', '8'],
          correctIndex: 2,
          explanation: 'k = 1 / (1 - MPC) = 1 / (1 - 0.8) = 5.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which is a quantitative credit control tool used by the Reserve Bank of India (RBI)?',
          options: ['Repo Rate', 'Income Tax', 'GST', 'Subsidies'],
          correctIndex: 0,
          explanation: 'Repo Rate, CRR, SLR, and Open Market Operations are RBI\'s quantitative monetary tools.',
        ),
        QuizQuestion(
          id: 4,
          question: 'If Cash Reserve Ratio (CRR) is 20%, what is the Money Multiplier?',
          options: ['2', '4', '5', '20'],
          correctIndex: 2,
          explanation: 'Money Multiplier = 1 / LRR = 1 / 0.20 = 5.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Value Added by a firm is calculated as:',
          options: ['Value of Output - Intermediate Consumption', 'Sales + Depreciation', 'GDP + Taxes', 'Imports - Exports'],
          correctIndex: 0,
          explanation: 'Gross Value Added (GVA_MP) = Value of Output minus Intermediate Consumption.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'english',
      keywords: ['flamingo', 'vistas', 'notice', 'article', 'poetic', 'comprehension', 'last lesson'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In "The Last Lesson", why was M. Hamel wearing his special green coat?',
          options: ['Prize day', 'It was his last French lesson in Alsace', 'Mayor\'s visit', 'His birthday'],
          correctIndex: 1,
          explanation: 'Berlin ordered only German in Alsace & Lorraine, making it M. Hamel\'s final French class.',
        ),
        QuizQuestion(
          id: 2,
          question: 'In Pablo Neruda\'s "Keeping Quiet", counting up to twelve symbolizes:',
          options: ['Calm introspection across hours/months', 'A race countdown', 'Twelve soldiers', 'Total death'],
          correctIndex: 0,
          explanation: 'Twelve signifies hours on a clock / months in a year, inviting universal peaceful introspection.',
        ),
        QuizQuestion(
          id: 3,
          question: 'What is the ideal word limit for a formal Notice in Class 12 Board Writing Skills?',
          options: ['20 words', '50 words', '150 words', '250 words'],
          correctIndex: 1,
          explanation: 'A CBSE Notice must be crisp, enclosed in a box, and strictly within 50 words.',
        ),
        QuizQuestion(
          id: 4,
          question: 'In "The Rattrap", what did the peddler leave as a Christmas gift for Edla Willmansson?',
          options: ['A silver watch', 'A small rattrap with the stolen 30 kronor and a letter', 'Iron shoes', 'A locket'],
          correctIndex: 1,
          explanation: 'He returned the crofter\'s 30 kronor inside a rattrap signed "Captain von Stahle".',
        ),
        QuizQuestion(
          id: 5,
          question: 'In "My Mother at Sixty-Six", why does Kamala Das look outside at "young trees sprinting"?',
          options: ['She was bored', 'To distract herself from the painful fear of losing her aging mother', 'She was sketching', 'To check rain'],
          correctIndex: 1,
          explanation: 'Vibrant young trees & children contrast sharply with her pale, aging mother.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'computer science',
      keywords: ['python', 'file', 'csv', 'binary', 'stack', 'sql', 'join', 'group by', 'queue'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In Python, which data structure follows the LIFO (Last-In, First-Out) principle?',
          options: ['Queue', 'Stack', 'Dictionary', 'Set'],
          correctIndex: 1,
          explanation: 'A Stack pushes and pops elements from the same top end — LIFO.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which Python file mode opens a binary file for writing (overwriting existing data)?',
          options: ['"r"', '"w+"', '"wb"', '"ab"'],
          correctIndex: 2,
          explanation: '"wb" opens a binary file in write mode (used with pickle.dump()).',
        ),
        QuizQuestion(
          id: 3,
          question: 'In SQL, which clause filters aggregated groups produced by GROUP BY?',
          options: ['WHERE', 'HAVING', 'ORDER BY', 'DISTINCT'],
          correctIndex: 1,
          explanation: 'WHERE filters rows before grouping; HAVING filters groups after GROUP BY.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which Python built-in module is used to read and write CSV files?',
          options: ['pickle', 'csv', 'json', 'math'],
          correctIndex: 1,
          explanation: 'Python\'s csv module provides csv.reader() and csv.writer().',
        ),
        QuizQuestion(
          id: 5,
          question: 'In SQL, what does an INNER JOIN return?',
          options: ['All rows from left table', 'Only rows with matching join values in both tables', 'Cartesian product', 'Only unmatched rows'],
          correctIndex: 1,
          explanation: 'INNER JOIN returns strictly the matching records from both joined tables.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'history',
      keywords: ['harappa', 'mohenjo', 'akbar', 'constitution', 'history', 'ashoka'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'The Great Bath was discovered at which Harappan site?',
          options: ['Harappa', 'Mohenjodaro', 'Lothal', 'Kalibangan'],
          correctIndex: 1,
          explanation: 'The Great Bath was excavated in the Citadel area of Mohenjodaro.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Who deciphered the Brahmi and Kharosthi scripts in the 1830s?',
          options: ['Alexander Cunningham', 'James Prinsep', 'John Marshall', 'R.E.M. Wheeler'],
          correctIndex: 1,
          explanation: 'James Prinsep unlocked Emperor Ashoka\'s inscriptions by deciphering Brahmi and Kharosthi.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Who wrote the Ain-i-Akbari chronicling Akbar\'s administration?',
          options: ['Al-Biruni', 'Abul Fazl', 'Ibn Battuta', 'Faizi'],
          correctIndex: 1,
          explanation: 'Abul Fazl authored Akbarnama, whose third volume is Ain-i-Akbari.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Who was Chairman of the Drafting Committee of the Indian Constitution?',
          options: ['Dr. Rajendra Prasad', 'Dr. B.R. Ambedkar', 'Jawaharlal Nehru', 'Sardar Patel'],
          correctIndex: 1,
          explanation: 'Dr. B.R. Ambedkar chaired the Drafting Committee.',
        ),
        QuizQuestion(
          id: 5,
          question: 'The Permanent Settlement of Bengal (1793) was introduced by:',
          options: ['Lord Dalhousie', 'Lord Cornwallis', 'Lord Wellesley', 'Warren Hastings'],
          correctIndex: 1,
          explanation: 'Lord Cornwallis fixed land revenue permanently with Zamindars in 1793.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'political science',
      keywords: ['ussr', 'asean', 'niti', 'un', 'cold war', 'political', 'reorganisation'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'In which year did the Soviet Union (USSR) officially disintegrate?',
          options: ['1985', '1989', '1991', '1995'],
          correctIndex: 2,
          explanation: 'The USSR dissolved in December 1991, ending the Cold War.',
        ),
        QuizQuestion(
          id: 2,
          question: 'Where is the ASEAN Secretariat headquartered?',
          options: ['Bangkok', 'Jakarta', 'Singapore', 'Manila'],
          correctIndex: 1,
          explanation: 'ASEAN\'s headquarters is in Jakarta, Indonesia.',
        ),
        QuizQuestion(
          id: 3,
          question: 'Which body replaced India\'s Planning Commission on January 1, 2015?',
          options: ['Finance Commission', 'NITI Aayog', 'Election Commission', 'NDC'],
          correctIndex: 1,
          explanation: 'NITI Aayog serves as the Government of India\'s policy think tank.',
        ),
        QuizQuestion(
          id: 4,
          question: 'How many permanent veto-holding members are in the UN Security Council?',
          options: ['3', '5', '10', '15'],
          correctIndex: 1,
          explanation: 'The 5 permanent members (P5) are USA, Russia, UK, France, and China.',
        ),
        QuizQuestion(
          id: 5,
          question: 'The States Reorganisation Act of 1956 reorganized Indian states mainly on the basis of:',
          options: ['Religion', 'Language', 'Population', 'Climate'],
          correctIndex: 1,
          explanation: 'The 1956 Act created states primarily along linguistic lines.',
        ),
      ],
    ),
    _ChapterQuizSet(
      studentClass: 12,
      subjectKey: 'geography',
      keywords: ['population', 'quaternary', 'golden quadrilateral', 'petroleum', 'geography', 'determinism'],
      questions: [
        QuizQuestion(
          id: 1,
          question: 'Which Indian state recorded the highest population density in the 2011 Census?',
          options: ['Uttar Pradesh', 'Bihar', 'West Bengal', 'Kerala'],
          correctIndex: 1,
          explanation: 'Bihar had the highest density at 1,106 persons per sq km (2011 Census).',
        ),
        QuizQuestion(
          id: 2,
          question: 'Which of the following is a Quaternary economic activity?',
          options: ['Mining', 'Textile manufacturing', 'Research & Information Technology', 'Fishing'],
          correctIndex: 2,
          explanation: 'Quaternary activities are knowledge-based services such as R&D and IT.',
        ),
        QuizQuestion(
          id: 3,
          question: 'The Golden Quadrilateral highway links which four metropolitan cities?',
          options: ['Delhi, Mumbai, Chennai, Kolkata', 'Delhi, Jaipur, Pune, Bengaluru', 'Mumbai, Kochi, Surat, Indore', 'Kolkata, Patna, Lucknow, Bhopal'],
          correctIndex: 0,
          explanation: 'The 5,846 km Golden Quadrilateral connects Delhi, Mumbai, Chennai, and Kolkata.',
        ),
        QuizQuestion(
          id: 4,
          question: 'Which mineral resource is popularly known as "Black Gold"?',
          options: ['Iron ore', 'Petroleum', 'Bauxite', 'Mica'],
          correctIndex: 1,
          explanation: 'Crude petroleum is called Black Gold for its immense economic value.',
        ),
        QuizQuestion(
          id: 5,
          question: 'Who proposed the concept of "Neo-Determinism" (Stop-and-Go Determinism)?',
          options: ['Friedrich Ratzel', 'Griffith Taylor', 'Vidal de la Blache', 'Ellen Semple'],
          correctIndex: 1,
          explanation: 'Griffith Taylor introduced Neo-Determinism as a balance between environmental determinism and possibilism.',
        ),
      ],
    ),
  ];

  static List<QuizQuestion> _generalBoardFallback(int studentClass, String subject, String chapter) {
    final topicLabel = chapter.trim().isNotEmpty ? '$subject — $chapter' : subject;
    return [
      QuizQuestion(
        id: 1,
        question: 'In Class $studentClass ($topicLabel) Board exams, what is the best way to structure a 5-mark answer?',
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
        question: 'Which revision method gives the highest retention for $topicLabel?',
        options: [
          'Passive re-reading once',
          'Active recall (self-quizzing + spaced repetition)',
          'Cramming the night before',
          'Highlighting every line in the book',
        ],
        correctIndex: 1,
        explanation: 'Active recall strengthens exam-day memory retrieval far better than passive rereading.',
      ),
      QuizQuestion(
        id: 3,
        question: 'How should you use the 15-minute reading time before your $subject Board exam?',
        options: [
          'Start writing immediately',
          'Scan all sections, mark confident questions, and plan time per section',
          'Look only at the last question',
          'Close the paper until the bell rings',
        ],
        correctIndex: 1,
        explanation: 'Smart reading-time planning prevents end-of-exam rush and boosts accuracy.',
      ),
      QuizQuestion(
        id: 4,
        question: 'When solving an assertion-reason question in $topicLabel, you should first verify:',
        options: [
          'Sentence length',
          'Whether Assertion and Reason are individually true before checking their link',
          'Always pick Option A',
          'Ignore the Reason statement',
        ],
        correctIndex: 1,
        explanation: 'Checking each statement independently first eliminates wrong choices cleanly.',
      ),
      QuizQuestion(
        id: 5,
        question: 'Why are Previous Year Questions (PYQs) crucial for $topicLabel?',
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
