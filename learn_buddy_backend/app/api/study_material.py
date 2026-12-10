import uuid
from typing import List, Dict, Any, Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import ChapterProgress

router = APIRouter(tags=["Study Material"])

# Curated NCERT Class 10 & Class 12 Curriculum Catalog (at least 10 chapters per subject)
CURRICULUM_CATALOG: Dict[int, Dict[str, List[Dict[str, Any]]]] = {
    10: {
        "Mathematics": [
            {"id": "c10_math_1", "title": "Real Numbers", "hours": "1.5h", "weightage": "High", "topics": ["Euclid's Division Lemma", "Fundamental Theorem of Arithmetic", "Irrational Numbers"]},
            {"id": "c10_math_2", "title": "Polynomials & Quadratic Equations", "hours": "2h", "weightage": "High", "topics": ["Zeroes of Polynomials", "Quadratic Formula", "Nature of Roots"]},
            {"id": "c10_math_5", "title": "Pair of Linear Equations in Two Variables", "hours": "2h", "weightage": "High", "topics": ["Graphical Method", "Substitution & Elimination", "Consistency Conditions"]},
            {"id": "c10_math_6", "title": "Arithmetic Progressions", "hours": "1.5h", "weightage": "High", "topics": ["nth Term Formula", "Sum of n Terms", "Word Problems"]},
            {"id": "c10_math_7", "title": "Triangles (Similarity & BPT)", "hours": "2.5h", "weightage": "Very High", "topics": ["Basic Proportionality Theorem", "AAA, SAS, SSS Similarity", "Right Triangle Properties"]},
            {"id": "c10_math_8", "title": "Coordinate Geometry", "hours": "1.5h", "weightage": "High", "topics": ["Distance Formula", "Section Formula", "Mid-point Theorem"]},
            {"id": "c10_math_3", "title": "Trigonometry & Heights/Distances", "hours": "2.5h", "weightage": "Very High", "topics": ["Trigonometric Ratios", "Identities", "Angle of Elevation & Depression"]},
            {"id": "c10_math_9", "title": "Circles (Tangents & Theorems)", "hours": "1.5h", "weightage": "High", "topics": ["Tangent Perpendicular to Radius", "Lengths of Tangents from External Point"]},
            {"id": "c10_math_10", "title": "Areas Related to Circles", "hours": "1.5h", "weightage": "Medium", "topics": ["Area of Sector", "Area of Segment", "Arc Length"]},
            {"id": "c10_math_4", "title": "Surface Areas, Volumes & Statistics", "hours": "2h", "weightage": "High", "topics": ["Combined Solids", "Mean, Median & Mode", "Ogive & Empirical Formula"]},
            {"id": "c10_math_11", "title": "Probability", "hours": "1h", "weightage": "Medium", "topics": ["Theoretical Probability", "Complementary Events", "Dice, Coins & Cards"]},
        ],
        "Science": [
            {"id": "c10_sci_1", "title": "Chemical Reactions & Equations", "hours": "1.5h", "weightage": "High", "topics": ["Balancing Equations", "Redox Reactions", "Corrosion & Rancidity"]},
            {"id": "c10_sci_5", "title": "Acids, Bases and Salts", "hours": "1.5h", "weightage": "High", "topics": ["pH Scale", "Chlor-Alkali Process", "Baking & Washing Soda, Plaster of Paris"]},
            {"id": "c10_sci_6", "title": "Metals and Non-metals", "hours": "2h", "weightage": "High", "topics": ["Reactivity Series", "Ionic Bonding", "Metallurgy & Refining"]},
            {"id": "c10_sci_7", "title": "Carbon and its Compounds", "hours": "2.5h", "weightage": "Very High", "topics": ["Covalent Bonding", "Homologous Series & IUPAC", "Ethanol, Ethanoic Acid & Soaps"]},
            {"id": "c10_sci_4", "title": "Life Processes & Heredity", "hours": "2h", "weightage": "Very High", "topics": ["Nutrition & Respiration", "Transportation & Excretion", "Mendel's Laws"]},
            {"id": "c10_sci_8", "title": "Control and Coordination", "hours": "1.5h", "weightage": "High", "topics": ["Reflex Arc & Brain", "Plant Hormones", "Endocrine Glands"]},
            {"id": "c10_sci_9", "title": "How do Organisms Reproduce?", "hours": "2h", "weightage": "High", "topics": ["Asexual Modes", "Flower Pollination", "Human Reproductive System"]},
            {"id": "c10_sci_2", "title": "Light — Reflection & Refraction", "hours": "2h", "weightage": "Very High", "topics": ["Mirror Formula", "Snell's Law", "Lens Power & Ray Diagrams"]},
            {"id": "c10_sci_10", "title": "The Human Eye and the Colourful World", "hours": "1.5h", "weightage": "Medium", "topics": ["Myopia & Hypermetropia", "Prism Dispersion", "Atmospheric Refraction & Scattering"]},
            {"id": "c10_sci_3", "title": "Electricity & Magnetic Effects", "hours": "2.5h", "weightage": "Very High", "topics": ["Ohm's Law", "Series & Parallel Resistors", "Fleming's Rules & Domestic Circuits"]},
            {"id": "c10_sci_11", "title": "Our Environment", "hours": "1h", "weightage": "Medium", "topics": ["Food Chains & 10% Law", "Biological Magnification", "Ozone Depletion & Waste Management"]},
        ],
        "Social Science": [
            {"id": "c10_sst_4", "title": "The Rise of Nationalism in Europe", "hours": "2h", "weightage": "High", "topics": ["French Revolution", "Unification of Germany & Italy", "Balkans"]},
            {"id": "c10_sst_1", "title": "Nationalism in India", "hours": "1.5h", "weightage": "Very High", "topics": ["Non-Cooperation Movement", "Civil Disobedience", "Salt March"]},
            {"id": "c10_sst_5", "title": "Print Culture and the Modern World", "hours": "1.5h", "weightage": "Medium", "topics": ["Gutenberg Press", "Print in India", "Censorship & Reform"]},
            {"id": "c10_sst_2", "title": "Resources, Agriculture & Minerals", "hours": "1.5h", "weightage": "High", "topics": ["Soil Types", "Cropping Patterns", "Energy Resources"]},
            {"id": "c10_sst_6", "title": "Forest, Wildlife & Water Resources", "hours": "1.5h", "weightage": "Medium", "topics": ["Conservation Projects", "Multi-Purpose River Projects", "Rainwater Harvesting"]},
            {"id": "c10_sst_7", "title": "Manufacturing Industries & Lifelines", "hours": "1.5h", "weightage": "High", "topics": ["Agro & Mineral Industries", "Industrial Pollution", "Roadways, Railways & Ports"]},
            {"id": "c10_sst_3", "title": "Power Sharing & Federalism", "hours": "1.5h", "weightage": "High", "topics": ["Belgium & Sri Lanka Models", "Decentralisation", "Indian Federal Structure"]},
            {"id": "c10_sst_8", "title": "Gender, Religion, Caste & Political Parties", "hours": "1.5h", "weightage": "High", "topics": ["Secularism", "Functions of Political Parties", "Party Reforms"]},
            {"id": "c10_sst_9", "title": "Development & Sectors of Indian Economy", "hours": "1.5h", "weightage": "High", "topics": ["HDI & Per Capita Income", "Primary, Secondary & Tertiary", "MGNREGA & Organised Sector"]},
            {"id": "c10_sst_10", "title": "Money, Credit & Globalisation", "hours": "1.5h", "weightage": "High", "topics": ["Formal vs Informal Credit", "SHGs", "MNCs & WTO"]},
        ],
        "English": [
            {"id": "c10_eng_1", "title": "Reading Comprehension & Grammar", "hours": "1h", "weightage": "High", "topics": ["Unseen Passages", "Tenses & Modals", "Reported Speech"]},
            {"id": "c10_eng_2", "title": "First Flight & Footprints Prose", "hours": "1.5h", "weightage": "High", "topics": ["Character Sketches", "Theme Extraction", "Formal Letter Writing"]},
            {"id": "c10_eng_3", "title": "A Letter to God & Nelson Mandela", "hours": "1.5h", "weightage": "High", "topics": ["Faith & Irony", "Apartheid Struggle", "Courage & Freedom"]},
            {"id": "c10_eng_4", "title": "Two Stories About Flying & Anne Frank", "hours": "1.5h", "weightage": "Medium", "topics": ["Young Seagull & Black Aeroplane", "Diary of Anne Frank"]},
            {"id": "c10_eng_5", "title": "Glimpses of India & Madam Rides the Bus", "hours": "1.5h", "weightage": "Medium", "topics": ["Baker from Goa, Coorg, Assam", "Valli's Bus Journey"]},
            {"id": "c10_eng_6", "title": "The Sermon at Benares & The Proposal", "hours": "1.5h", "weightage": "High", "topics": ["Buddha's Teachings", "Chekhov's One-Act Play"]},
            {"id": "c10_eng_7", "title": "First Flight Poetry (Dust of Snow to Amanda!)", "hours": "1.5h", "weightage": "High", "topics": ["Poetic Devices", "Fire & Ice", "A Tiger in the Zoo"]},
            {"id": "c10_eng_8", "title": "The Trees, Fog & Custard the Dragon", "hours": "1h", "weightage": "Medium", "topics": ["Symbolism & Imagery", "Ballad & Humour"]},
            {"id": "c10_eng_9", "title": "A Triumph of Surgery & The Thief's Story", "hours": "1.5h", "weightage": "High", "topics": ["Tricki & Mrs Pumphrey", "Hari Singh & Anil"]},
            {"id": "c10_eng_10", "title": "Footprints Without Feet, Bholi & The Necklace", "hours": "1.5h", "weightage": "High", "topics": ["Griffin's Invisibility", "Matilda Loisel", "Education & Empowerment"]},
        ],
        "Hindi": [
            {"id": "c10_hin_1", "title": "Kshitij & Kritika Sahitya", "hours": "1.5h", "weightage": "High", "topics": ["Kavya Khand", "Gadya Khand", "Vyakaran & Patra Lekhan"]},
            {"id": "c10_hin_2", "title": "Surdas ke Pad & Ram-Lakshman-Parshuram Samvad", "hours": "1.5h", "weightage": "High", "topics": ["Bhramargeet", "Tulsidas Chaupai & Doha"]},
            {"id": "c10_hin_3", "title": "Aatmakathya, Utsah & At Nahi Rahi Hai", "hours": "1.5h", "weightage": "Medium", "topics": ["Jaishankar Prasad", "Suryakant Tripathi Nirala"]},
            {"id": "c10_hin_4", "title": "Yah Danturit Muskan & Sangatkar", "hours": "1h", "weightage": "Medium", "topics": ["Nagarjun", "Manglesh Dabral"]},
            {"id": "c10_hin_5", "title": "Netaji ka Chashma & Balgobin Bhagat", "hours": "1.5h", "weightage": "High", "topics": ["Deshbhakti", "Samajik Kuritiyon par Prahar"]},
            {"id": "c10_hin_6", "title": "Lakhnavi Andaaz & Ek Kahani Yah Bhi", "hours": "1.5h", "weightage": "Medium", "topics": ["Yashpal Vyangya", "Mannu Bhandari"]},
            {"id": "c10_hin_7", "title": "Naubatkhane mein Ibadat & Sanskriti", "hours": "1.5h", "weightage": "Medium", "topics": ["Bismillah Khan", "Sabhyata aur Sanskriti"]},
            {"id": "c10_hin_8", "title": "Mata ka Aanchal & Sana Sana Hath Jodi", "hours": "1.5h", "weightage": "High", "topics": ["Kritika", "Bal Manovigyan & Yatra Vrittant"]},
            {"id": "c10_hin_9", "title": "Vyakaran: Vakya Bhed, Vachya, Pad Parichay & Alankar", "hours": "2h", "weightage": "Very High", "topics": ["Saral-Sanyukt-Mishra Vakya", "Kartri-Karm-Bhav Vachya", "Shlesh, Utpreksha, Atishayokti"]},
            {"id": "c10_hin_10", "title": "Patra, Anuchhed, Vigyapan & Swavritt Lekhan", "hours": "1.5h", "weightage": "High", "topics": ["Aupcharik-Anaupcharik Patra", "E-mail & Sandesh Lekhan"]},
        ],
        "Computer Applications/IT": [
            {"id": "c10_it_1", "title": "Internet Basics & Web Services", "hours": "1.5h", "weightage": "High", "topics": ["HTTP/HTTPS & Protocols", "Email, Search Engines & Cloud"]},
            {"id": "c10_it_2", "title": "HTML5 Fundamentals & Formatting", "hours": "1.5h", "weightage": "High", "topics": ["HTML Tags & Attributes", "Headings, Paragraphs & Links"]},
            {"id": "c10_it_3", "title": "Tables, Lists & Forms in HTML", "hours": "1.5h", "weightage": "High", "topics": ["Ordered/Unordered Lists", "Rowspan/Colspan", "Input Controls"]},
            {"id": "c10_it_4", "title": "Cascading Style Sheets (CSS)", "hours": "1.5h", "weightage": "Medium", "topics": ["Inline, Internal & External CSS", "Selectors & Box Model"]},
            {"id": "c10_it_5", "title": "Cyber Ethics, Security & Digital Footprint", "hours": "1.5h", "weightage": "High", "topics": ["Netiquettes & Plagiarism", "Malware, Phishing & Firewalls"]},
            {"id": "c10_it_6", "title": "Digital Documentation (Styles & Templates)", "hours": "1.5h", "weightage": "High", "topics": ["Styles & Formatting", "Images & Table of Contents"]},
            {"id": "c10_it_7", "title": "Electronic Spreadsheet (Macros & Solver)", "hours": "2h", "weightage": "High", "topics": ["Data Consolidation", "Goal Seek & Scenarios", "Recording Macros"]},
            {"id": "c10_it_8", "title": "Database Management System (RDBMS & SQL)", "hours": "2h", "weightage": "Very High", "topics": ["Primary & Foreign Keys", "SELECT, INSERT, UPDATE", "Forms & Reports"]},
            {"id": "c10_it_9", "title": "Web Applications & Networking", "hours": "1.5h", "weightage": "Medium", "topics": ["Accessibility Options", "LAN/WAN & Instant Messaging"]},
            {"id": "c10_it_10", "title": "Workplace Safety & Communication Skills", "hours": "1h", "weightage": "Medium", "topics": ["7 Cs of Communication", "Stress Management & Green Skills"]},
        ],
        "Sanskrit": [
            {"id": "c10_skt_1", "title": "Shuchiparyavaranam", "hours": "1h", "weightage": "High", "topics": ["Anvaya & Bhavartha", "Environmental Awareness"]},
            {"id": "c10_skt_2", "title": "Buddhirbalavati Sada", "hours": "1h", "weightage": "High", "topics": ["Shukasaptati Katha", "Prashna Nirmana"]},
            {"id": "c10_skt_3", "title": "Shishulalanam & Janani Tulyavatsala", "hours": "1.5h", "weightage": "Medium", "topics": ["Kundamala Natak", "Mahabharata Katha"]},
            {"id": "c10_skt_4", "title": "Subhashitani", "hours": "1.5h", "weightage": "High", "topics": ["Shloka Anvaya", "Paryayapada & Vilomapada"]},
            {"id": "c10_skt_5", "title": "Sauhardam Prakriteh Shobha", "hours": "1.5h", "weightage": "Medium", "topics": ["Samvad Patha", "Unity in Nature"]},
            {"id": "c10_skt_6", "title": "Vichitrah Sakshi & Suktayah", "hours": "1.5h", "weightage": "High", "topics": ["Moral Values", "Thirukkural Suktayah"]},
            {"id": "c10_skt_7", "title": "Anyoktayah & Bhukampavibhishika", "hours": "1h", "weightage": "Medium", "topics": ["Bhukampa Disaster Awareness", "Poetic Meaning"]},
            {"id": "c10_skt_8", "title": "Sandhi & Samas Prakaranam", "hours": "2h", "weightage": "Very High", "topics": ["Vyanjana & Visarga Sandhi", "Tatpurusha, Bahuvrihi, Dvandva"]},
            {"id": "c10_skt_9", "title": "Pratyaya, Vachya & Samaya Lekhanam", "hours": "1.5h", "weightage": "High", "topics": ["Matup, Thak, Tva, Tal", "Kartri-Karm Vachya"]},
            {"id": "c10_skt_10", "title": "Apathit Avabodhanam, Patra & Chitra Varnanam", "hours": "1.5h", "weightage": "High", "topics": ["Unseen Passage", "Formal/Informal Letters", "Sentence Framing"]},
        ],
    },
    12: {
        "Mathematics": [
            {"id": "c12_math_1", "title": "Relations, Functions & Matrices", "hours": "2h", "weightage": "High", "topics": ["Equivalence Relations", "One-One & Onto Functions", "Matrix Algebra & Transpose"]},
            {"id": "c12_math_5", "title": "Inverse Trigonometric Functions", "hours": "1.5h", "weightage": "Medium", "topics": ["Principal Value Branches", "Domain & Range", "Elementary Properties"]},
            {"id": "c12_math_6", "title": "Determinants & System of Linear Equations", "hours": "2h", "weightage": "High", "topics": ["Area of Triangle", "Adjoint & Inverse of Matrix", "Matrix Method AX = B"]},
            {"id": "c12_math_2", "title": "Calculus — Continuity, Differentiation & Integrals", "hours": "3h", "weightage": "Very High", "topics": ["Chain Rule", "Logarithmic & Parametric Differentiation", "Second Order Derivatives"]},
            {"id": "c12_math_7", "title": "Applications of Derivatives (Maxima & Minima)", "hours": "2h", "weightage": "High", "topics": ["Increasing & Decreasing Functions", "Rate of Change", "Local & Absolute Extrema"]},
            {"id": "c12_math_8", "title": "Integrals & Definite Integration", "hours": "2.5h", "weightage": "Very High", "topics": ["Substitution & Partial Fractions", "Integration by Parts", "King's Property"]},
            {"id": "c12_math_9", "title": "Applications of Integrals (Area Under Curves)", "hours": "1.5h", "weightage": "High", "topics": ["Area Bounded by Parabola, Circle & Line", "Definite Integral Limits"]},
            {"id": "c12_math_10", "title": "Differential Equations", "hours": "2h", "weightage": "High", "topics": ["Order & Degree", "Variable Separable & Homogeneous", "Linear Differential Equations"]},
            {"id": "c12_math_3", "title": "Vectors & 3D Geometry", "hours": "2h", "weightage": "Very High", "topics": ["Dot & Cross Product", "Shortest Distance Between Skew Lines", "Direction Cosines"]},
            {"id": "c12_math_4", "title": "Probability & Linear Programming", "hours": "1.5h", "weightage": "High", "topics": ["Bayes' Theorem", "Random Variables", "Graphical Optimization"]},
        ],
        "Physics": [
            {"id": "c12_phy_1", "title": "Electric Charges, Fields & Gauss's Law", "hours": "2h", "weightage": "Very High", "topics": ["Coulomb's Law", "Electric Dipole", "Gauss's Theorem Applications"]},
            {"id": "c12_phy_5", "title": "Electrostatic Potential & Capacitance", "hours": "2h", "weightage": "High", "topics": ["Equipotential Surfaces", "Parallel Plate Capacitor", "Energy Stored & Dielectrics"]},
            {"id": "c12_phy_2", "title": "Current Electricity & Magnetism", "hours": "2.5h", "weightage": "Very High", "topics": ["Kirchhoff's Laws", "Wheatstone Bridge", "Drift Velocity & Internal Resistance"]},
            {"id": "c12_phy_6", "title": "Moving Charges, Magnetism & Matter", "hours": "2h", "weightage": "High", "topics": ["Biot-Savart & Ampere's Law", "Moving Coil Galvanometer", "Dia, Para & Ferromagnetism"]},
            {"id": "c12_phy_7", "title": "Electromagnetic Induction & Alternating Current", "hours": "2.5h", "weightage": "Very High", "topics": ["Faraday's & Lenz's Law", "LCR Series Resonance", "Transformers & Power Factor"]},
            {"id": "c12_phy_8", "title": "Electromagnetic Waves", "hours": "1h", "weightage": "Medium", "topics": ["Displacement Current", "Properties of EM Waves", "Electromagnetic Spectrum"]},
            {"id": "c12_phy_3", "title": "Ray & Wave Optics", "hours": "2.5h", "weightage": "Very High", "topics": ["Lens Maker's Formula", "Young's Double Slit", "Diffraction & Huygens Principle"]},
            {"id": "c12_phy_9", "title": "Dual Nature of Radiation & Matter", "hours": "1.5h", "weightage": "High", "topics": ["Einstein's Photoelectric Equation", "Stopping Potential", "de Broglie Wavelength"]},
            {"id": "c12_phy_10", "title": "Atoms & Nuclei", "hours": "1.5h", "weightage": "High", "topics": ["Bohr Model & Hydrogen Spectrum", "Mass Defect & Binding Energy", "Fission & Fusion"]},
            {"id": "c12_phy_4", "title": "Dual Nature, Atoms & Semiconductors", "hours": "2h", "weightage": "High", "topics": ["Energy Bands", "p-n Junction Diode", "Half-Wave & Full-Wave Rectifier"]},
        ],
        "Chemistry": [
            {"id": "c12_chem_1", "title": "Solutions & Electrochemistry", "hours": "2h", "weightage": "Very High", "topics": ["Raoult's Law", "Colligative Properties", "Van't Hoff Factor"]},
            {"id": "c12_chem_4", "title": "Electrochemistry & Nernst Equation", "hours": "2h", "weightage": "Very High", "topics": ["Nernst Equation", "Kohlrausch Law", "Faraday's Laws & Batteries"]},
            {"id": "c12_chem_2", "title": "Chemical Kinetics & Coordination Compounds", "hours": "2h", "weightage": "High", "topics": ["First Order Rate Law", "Half-Life & Arrhenius Equation", "Molecularity vs Order"]},
            {"id": "c12_chem_5", "title": "d- and f-Block Elements", "hours": "2h", "weightage": "High", "topics": ["Variable Oxidation States", "Lanthanoid Contraction", "KMnO4 & K2Cr2O7"]},
            {"id": "c12_chem_6", "title": "Coordination Compounds & Crystal Field Theory", "hours": "2h", "weightage": "Very High", "topics": ["IUPAC Nomenclature", "Isomerism & VBT", "Crystal Field Splitting"]},
            {"id": "c12_chem_7", "title": "Haloalkanes and Haloarenes", "hours": "2h", "weightage": "High", "topics": ["SN1 vs SN2 Mechanisms", "Optical Activity", "Electrophilic Substitution"]},
            {"id": "c12_chem_8", "title": "Alcohols, Phenols and Ethers", "hours": "2h", "weightage": "High", "topics": ["Acidic Strength of Phenol", "Lucas Test", "Kolbe, Reimer-Tiemann & Williamson"]},
            {"id": "c12_chem_3", "title": "Aldehydes, Ketones & Carboxylic Acids", "hours": "2.5h", "weightage": "Very High", "topics": ["Aldol Condensation", "Cannizzaro Reaction", "Tollen's & Fehling's Tests"]},
            {"id": "c12_chem_9", "title": "Amines & Diazonium Salts", "hours": "1.5h", "weightage": "High", "topics": ["Basic Strength Order", "Hinsberg Test", "Hoffmann Bromamide & Coupling"]},
            {"id": "c12_chem_10", "title": "Biomolecules (Carbohydrates, Proteins & Nucleic Acids)", "hours": "1.5h", "weightage": "High", "topics": ["Glucose Reactions", "Peptide Bond & Denaturation", "DNA vs RNA & Vitamins"]},
        ],
        "Biology": [
            {"id": "c12_bio_3", "title": "Sexual Reproduction in Flowering Plants", "hours": "2h", "weightage": "High", "topics": ["Microsporogenesis & Embryo Sac", "Pollination & Double Fertilisation", "Apomixis & Polyembryony"]},
            {"id": "c12_bio_4", "title": "Human Reproduction & Reproductive Health", "hours": "2h", "weightage": "High", "topics": ["Gametogenesis & Menstrual Cycle", "Placenta & Parturition", "ART & Contraception"]},
            {"id": "c12_bio_5", "title": "Principles of Inheritance and Variation", "hours": "2.5h", "weightage": "Very High", "topics": ["Mendelian Laws & Linkage", "Sex Determination", "Genetic Disorders & Pedigree"]},
            {"id": "c12_bio_1", "title": "Molecular Basis of Inheritance", "hours": "2.5h", "weightage": "Very High", "topics": ["DNA Replication", "Transcription & Lac Operon", "Human Genome & DNA Fingerprinting"]},
            {"id": "c12_bio_6", "title": "Evolution", "hours": "1.5h", "weightage": "Medium", "topics": ["Hardy-Weinberg Principle", "Adaptive Radiation", "Natural Selection & Human Evolution"]},
            {"id": "c12_bio_7", "title": "Human Health and Disease", "hours": "2h", "weightage": "High", "topics": ["Immunity & Antibodies", "Malaria, Typhoid, AIDS & Cancer", "Drug & Alcohol Abuse"]},
            {"id": "c12_bio_8", "title": "Microbes in Human Welfare", "hours": "1h", "weightage": "Medium", "topics": ["Antibiotics & Bioactive Molecules", "Sewage Treatment & Biogas", "Biofertilisers"]},
            {"id": "c12_bio_2", "title": "Biotechnology: Principles & Applications", "hours": "2h", "weightage": "Very High", "topics": ["PCR & Gel Electrophoresis", "Recombinant DNA", "Bt Crops, RNAi & Gene Therapy"]},
            {"id": "c12_bio_9", "title": "Organisms and Populations", "hours": "1.5h", "weightage": "High", "topics": ["Population Attributes & Growth Models", "Mutualism, Predation & Parasitism"]},
            {"id": "c12_bio_10", "title": "Ecosystem, Biodiversity & Conservation", "hours": "1.5h", "weightage": "High", "topics": ["Ecological Pyramids & Energy Flow", "Species-Area Relationship", "In-situ & Ex-situ Conservation"]},
        ],
        "Accountancy": [
            {"id": "c12_acc_3", "title": "Accounting for Partnership Firms: Fundamentals", "hours": "2h", "weightage": "Very High", "topics": ["Profit & Loss Appropriation A/c", "Interest on Capital & Drawings", "Past Adjustments & Guarantee"]},
            {"id": "c12_acc_1", "title": "Partnership Firms & Goodwill", "hours": "2h", "weightage": "High", "topics": ["Average, Super & Capitalisation Methods", "Sacrificing & Gaining Ratio"]},
            {"id": "c12_acc_4", "title": "Admission of a Partner", "hours": "2.5h", "weightage": "Very High", "topics": ["New Profit Sharing Ratio", "Revaluation Account", "Capital Adjustment"]},
            {"id": "c12_acc_5", "title": "Retirement and Death of a Partner", "hours": "2h", "weightage": "High", "topics": ["Deceased Partner's Share of Profit", "Executor's Account"]},
            {"id": "c12_acc_6", "title": "Dissolution of a Partnership Firm", "hours": "2h", "weightage": "High", "topics": ["Realisation Account", "Partner's Loan & Capital Settlement"]},
            {"id": "c12_acc_7", "title": "Company Accounts: Issue of Shares", "hours": "2.5h", "weightage": "Very High", "topics": ["Pro-rata Allotment", "Calls in Arrears & Forfeiture", "Reissue & Capital Reserve"]},
            {"id": "c12_acc_8", "title": "Issue and Redemption of Debentures", "hours": "1.5h", "weightage": "High", "topics": ["Collateral Security", "Issue at Discount/Premium", "Writing off Loss on Issue"]},
            {"id": "c12_acc_9", "title": "Financial Statements & Comparative Tools", "hours": "1.5h", "weightage": "Medium", "topics": ["Schedule III Balance Sheet", "Comparative & Common-Size Statements"]},
            {"id": "c12_acc_10", "title": "Accounting Ratios & Analysis", "hours": "2h", "weightage": "High", "topics": ["Liquidity & Solvency Ratios", "Activity & Profitability Ratios"]},
            {"id": "c12_acc_2", "title": "Company Accounts & Cash Flow Statement", "hours": "2.5h", "weightage": "Very High", "topics": ["Operating Activities", "Investing & Financing Cash Flows", "Provision for Tax & Machinery A/c"]},
        ],
        "Business Studies": [
            {"id": "c12_bst_2", "title": "Nature and Significance of Management", "hours": "1.5h", "weightage": "High", "topics": ["Effectiveness vs Efficiency", "Levels of Management", "Coordination"]},
            {"id": "c12_bst_1", "title": "Principles of Management & Marketing", "hours": "2h", "weightage": "Very High", "topics": ["Fayol's 14 Principles", "Taylor's Scientific Management", "4Ps of Marketing"]},
            {"id": "c12_bst_3", "title": "Business Environment", "hours": "1h", "weightage": "Medium", "topics": ["PESTL Dimensions", "Demonetisation & LPG Impact"]},
            {"id": "c12_bst_4", "title": "Planning & Organising", "hours": "2h", "weightage": "High", "topics": ["Types of Plans", "Functional vs Divisional Structure", "Delegation & Decentralisation"]},
            {"id": "c12_bst_5", "title": "Staffing", "hours": "1.5h", "weightage": "High", "topics": ["Internal vs External Recruitment", "Selection Process", "On-the-Job & Off-the-Job Training"]},
            {"id": "c12_bst_6", "title": "Directing", "hours": "2h", "weightage": "Very High", "topics": ["Maslow's Hierarchy", "Leadership Styles", "Communication Barriers"]},
            {"id": "c12_bst_7", "title": "Controlling", "hours": "1h", "weightage": "Medium", "topics": ["Controlling Process", "Management by Exception", "Critical Point Control"]},
            {"id": "c12_bst_8", "title": "Financial Management", "hours": "2h", "weightage": "Very High", "topics": ["Trading on Equity", "Capital Structure", "Fixed & Working Capital"]},
            {"id": "c12_bst_9", "title": "Financial Markets", "hours": "1.5h", "weightage": "High", "topics": ["Money vs Capital Market", "Stock Exchange Trading", "SEBI Functions"]},
            {"id": "c12_bst_10", "title": "Marketing Management & Consumer Protection", "hours": "2h", "weightage": "High", "topics": ["Branding, Packaging & Pricing", "Consumer Rights", "Three-Tier Redressal Machinery"]},
        ],
        "Economics": [
            {"id": "c12_eco_1", "title": "National Income & Money Banking", "hours": "2h", "weightage": "Very High", "topics": ["GDP vs GNP", "Value Added, Income & Expenditure Methods", "Circular Flow"]},
            {"id": "c12_eco_2", "title": "Money and Banking (RBI & Credit Creation)", "hours": "1.5h", "weightage": "High", "topics": ["Money Multiplier", "Repo, Reverse Repo & CRR/SLR", "Functions of RBI"]},
            {"id": "c12_eco_3", "title": "Determination of Income and Employment", "hours": "2h", "weightage": "Very High", "topics": ["MPC, MPS & Investment Multiplier", "Excess & Deficient Demand", "Fiscal & Monetary Measures"]},
            {"id": "c12_eco_4", "title": "Government Budget and the Economy", "hours": "1.5h", "weightage": "High", "topics": ["Revenue vs Capital Budget", "Fiscal, Revenue & Primary Deficit"]},
            {"id": "c12_eco_5", "title": "Balance of Payments & Foreign Exchange", "hours": "1.5h", "weightage": "High", "topics": ["Current vs Capital Account", "Managed Floating Exchange Rate"]},
            {"id": "c12_eco_6", "title": "Indian Economy on the Eve of Independence", "hours": "1.5h", "weightage": "High", "topics": ["Colonial Exploitation", "Agriculture, Industry & Trade"]},
            {"id": "c12_eco_7", "title": "Indian Economy (1950–1990) & LPG Reforms", "hours": "2h", "weightage": "High", "topics": ["Five-Year Plans & Green Revolution", "1991 Liberalisation, Privatisation & Globalisation"]},
            {"id": "c12_eco_8", "title": "Human Capital Formation & Rural Development", "hours": "1.5h", "weightage": "High", "topics": ["Education & Health Investment", "NABARD, Organic Farming & Diversification"]},
            {"id": "c12_eco_9", "title": "Employment & Sustainable Development", "hours": "1.5h", "weightage": "High", "topics": ["Worker-Population Ratio", "Informalisation", "Environment & Carrying Capacity"]},
            {"id": "c12_eco_10", "title": "Comparative Development: India, China & Pakistan", "hours": "1.5h", "weightage": "High", "topics": ["GLF & One-Child Policy", "HDI & Sectoral Contribution"]},
        ],
        "English": [
            {"id": "c12_eng_1", "title": "Flamingo, Vistas & Unseen Comprehension", "hours": "1.5h", "weightage": "High", "topics": ["Critical Reading", "Inference & Vocabulary", "Poetic Devices"]},
            {"id": "c12_eng_2", "title": "The Last Lesson & Lost Spring", "hours": "1.5h", "weightage": "High", "topics": ["Linguistic Chauvinism", "Child Labour & Poverty"]},
            {"id": "c12_eng_3", "title": "Deep Water & The Rattrap", "hours": "1.5h", "weightage": "High", "topics": ["Overcoming Fear", "Compassion & Redemption"]},
            {"id": "c12_eng_4", "title": "Indigo, Poets and Pancakes & Going Places", "hours": "2h", "weightage": "High", "topics": ["Champaran Satyagraha", "Gemini Studios", "Adolescent Hero-Worship"]},
            {"id": "c12_eng_5", "title": "The Interview & Flamingo Poetry", "hours": "1.5h", "weightage": "High", "topics": ["My Mother at Sixty-Six", "Keeping Quiet & A Thing of Beauty"]},
            {"id": "c12_eng_6", "title": "A Roadside Stand & Aunt Jennifer's Tigers", "hours": "1h", "weightage": "Medium", "topics": ["Rural-Urban Divide", "Patriarchy & Art"]},
            {"id": "c12_eng_7", "title": "The Third Level & The Tiger King", "hours": "1.5h", "weightage": "High", "topics": ["Escapism & Fantasy", "Satire on Power & Fate"]},
            {"id": "c12_eng_8", "title": "Journey to the End of the Earth & The Enemy", "hours": "1.5h", "weightage": "High", "topics": ["Antarctica Ecology", "Humanity Beyond War"]},
            {"id": "c12_eng_9", "title": "On the Face of It & Memories of Childhood", "hours": "1.5h", "weightage": "High", "topics": ["Disability & Acceptance", "Zitkala-Sa & Bama"]},
            {"id": "c12_eng_10", "title": "Creative Writing: Notice, Invitations, Letters, Report & Article", "hours": "1.5h", "weightage": "Very High", "topics": ["Job Application & Letter to Editor", "Event Report & Article Format"]},
        ],
        "History": [
            {"id": "c12_his_1", "title": "Bricks, Beads and Bones (Harappan Civilisation)", "hours": "1.5h", "weightage": "High", "topics": ["Mohenjodaro Town Planning", "Seals, Script & Trade"]},
            {"id": "c12_his_2", "title": "Kings, Farmers and Towns", "hours": "1.5h", "weightage": "High", "topics": ["Ashokan Inscriptions", "Mauryan Administration & Guilds"]},
            {"id": "c12_his_3", "title": "Kinship, Caste and Class", "hours": "1.5h", "weightage": "Medium", "topics": ["Mahabharata Critical Edition", "Varna & Jati"]},
            {"id": "c12_his_4", "title": "Thinkers, Beliefs and Buildings", "hours": "2h", "weightage": "High", "topics": ["Sanchi Stupa", "Buddhism & Jainism", "Temple Architecture"]},
            {"id": "c12_his_5", "title": "Through the Eyes of Travellers", "hours": "1.5h", "weightage": "Medium", "topics": ["Al-Biruni, Ibn Battuta & Bernier"]},
            {"id": "c12_his_6", "title": "Bhakti-Sufi Traditions", "hours": "2h", "weightage": "High", "topics": ["Alvars & Nayanars", "Kabir, Nanak, Mirabai & Chishti Silsila"]},
            {"id": "c12_his_7", "title": "An Imperial Capital: Vijayanagara", "hours": "1.5h", "weightage": "High", "topics": ["Hampi Architecture", "Krishnadeva Raya & Amara-Nayaka"]},
            {"id": "c12_his_8", "title": "Peasants, Zamindars and the State (Mughals)", "hours": "1.5h", "weightage": "Medium", "topics": ["Ain-i Akbari", "Land Revenue & Panchayats"]},
            {"id": "c12_his_9", "title": "Colonialism, Countryside & Rebels of 1857", "hours": "2h", "weightage": "Very High", "topics": ["Permanent Settlement & Santhals", "1857 Revolt Leaders & Causes"]},
            {"id": "c12_his_10", "title": "Mahatma Gandhi & Framing the Constitution", "hours": "2h", "weightage": "Very High", "topics": ["Quit India & Partition", "Constituent Assembly Debates"]},
        ],
        "Political Science": [
            {"id": "c12_pol_1", "title": "The End of Bipolarity", "hours": "1.5h", "weightage": "High", "topics": ["Soviet Disintegration", "Shock Therapy", "India-Russia Relations"]},
            {"id": "c12_pol_2", "title": "Contemporary Centres of Power", "hours": "1.5h", "weightage": "High", "topics": ["European Union & ASEAN", "Rise of China, Japan & South Korea"]},
            {"id": "c12_pol_3", "title": "Contemporary South Asia", "hours": "1.5h", "weightage": "High", "topics": ["Pakistan, Bangladesh & Sri Lanka", "SAARC & India-Neighbourhood"]},
            {"id": "c12_pol_4", "title": "International Organisations", "hours": "1.5h", "weightage": "High", "topics": ["UN Reform & Security Council", "IMF, World Bank & WTO"]},
            {"id": "c12_pol_5", "title": "Security, Environment & Globalisation", "hours": "2h", "weightage": "High", "topics": ["Traditional vs Non-Traditional Security", "Kyoto/Paris & Common Property", "Cultural & Economic Globalisation"]},
            {"id": "c12_pol_6", "title": "Challenges of Nation Building", "hours": "1.5h", "weightage": "Very High", "topics": ["Partition & Princely States", "States Reorganisation Commission"]},
            {"id": "c12_pol_7", "title": "Era of One-Party Dominance & Planned Development", "hours": "1.5h", "weightage": "High", "topics": ["First Three General Elections", "Planning Commission & NITI Aayog"]},
            {"id": "c12_pol_8", "title": "India's External Relations", "hours": "1.5h", "weightage": "High", "topics": ["NAM & Panchsheel", "1962, 1965, 1971 Wars & Nuclear Policy"]},
            {"id": "c12_pol_9", "title": "Crisis of Democratic Order (1975 Emergency)", "hours": "1.5h", "weightage": "High", "topics": ["JP Movement & Navnirman", "Emergency Lessons & Janata Party"]},
            {"id": "c12_pol_10", "title": "Regional Aspirations & Recent Developments", "hours": "2h", "weightage": "Very High", "topics": ["Punjab, J&K & North-East", "Mandal Commission & Coalition Era"]},
        ],
        "Geography": [
            {"id": "c12_geo_1", "title": "Human Geography: Nature and Scope", "hours": "1h", "weightage": "Medium", "topics": ["Determinism, Possibilism & Neo-Determinism"]},
            {"id": "c12_geo_2", "title": "The World Population & Human Development", "hours": "1.5h", "weightage": "High", "topics": ["Demographic Transition", "HDI Four Pillars"]},
            {"id": "c12_geo_3", "title": "Primary Activities", "hours": "1.5h", "weightage": "High", "topics": ["Subsistence vs Plantation Agriculture", "Mining & Pastoralism"]},
            {"id": "c12_geo_4", "title": "Secondary, Tertiary & Quaternary Activities", "hours": "2h", "weightage": "High", "topics": ["Industrial Location", "IT, KPO & Tourism Services"]},
            {"id": "c12_geo_5", "title": "Transport, Communication & International Trade", "hours": "2h", "weightage": "Very High", "topics": ["Suez & Panama Canals", "Trans-Siberian Railway & WTO"]},
            {"id": "c12_geo_6", "title": "India: Population & Human Settlements", "hours": "1.5h", "weightage": "High", "topics": ["Population Density & Composition", "Rural & Urban Settlement Types"]},
            {"id": "c12_geo_7", "title": "Land Resources, Agriculture & Water Resources", "hours": "2h", "weightage": "High", "topics": ["Cropping Seasons", "Watershed Management & Rainwater Harvesting"]},
            {"id": "c12_geo_8", "title": "Mineral and Energy Resources", "hours": "1.5h", "weightage": "High", "topics": ["Ferrous/Non-Ferrous Belts", "Coal, Petroleum & Solar/Wind Energy"]},
            {"id": "c12_geo_9", "title": "Planning & Sustainable Development in India", "hours": "1.5h", "weightage": "Medium", "topics": ["Indira Gandhi Canal Command", "Hill Area & Tribal Development"]},
            {"id": "c12_geo_10", "title": "Transport, Trade & Geographical Perspective on Issues", "hours": "1.5h", "weightage": "High", "topics": ["Golden Quadrilateral & Ports", "Pollution, Slums & Land Degradation"]},
        ],
        "Computer Science": [
            {"id": "c12_cs_1", "title": "Python File Handling, Stacks & SQL", "hours": "2h", "weightage": "Very High", "topics": ["Text, Binary & CSV Files", "Stack Push/Pop", "SQL Joins & Group By"]},
            {"id": "c12_cs_2", "title": "Revision of Python & Functions", "hours": "1.5h", "weightage": "High", "topics": ["Scope (LEGB)", "Default & Keyword Arguments", "Mutable vs Immutable"]},
            {"id": "c12_cs_3", "title": "Exception Handling in Python", "hours": "1h", "weightage": "Medium", "topics": ["try-except-else-finally", "Built-in Exceptions & raise"]},
            {"id": "c12_cs_4", "title": "Text File Handling (read, write, seek)", "hours": "1.5h", "weightage": "High", "topics": ["read(), readline(), readlines()", "with open() Context Manager"]},
            {"id": "c12_cs_5", "title": "Binary & CSV File Operations", "hours": "1.5h", "weightage": "High", "topics": ["pickle.dump & pickle.load", "csv.reader & csv.writer"]},
            {"id": "c12_cs_6", "title": "Data Structures: Stacks (LIFO)", "hours": "1.5h", "weightage": "High", "topics": ["Push, Pop, Peek & Underflow", "List-Based Stack Problems"]},
            {"id": "c12_cs_7", "title": "Computer Networks & Protocols", "hours": "2h", "weightage": "Very High", "topics": ["Topologies & Transmission Media", "TCP/IP, HTTP, FTP, SMTP, VoIP"]},
            {"id": "c12_cs_8", "title": "Relational Database & SQL Queries", "hours": "2h", "weightage": "Very High", "topics": ["DDL & DML Commands", "Aggregate Functions & HAVING"]},
            {"id": "c12_cs_9", "title": "SQL Joins & Table Constraints", "hours": "1.5h", "weightage": "High", "topics": ["Equi-Join & Natural Join", "Primary, Foreign, Unique & Check"]},
            {"id": "c12_cs_10", "title": "Interface Python with MySQL", "hours": "1.5h", "weightage": "High", "topics": ["mysql.connector", "cursor.execute, fetchone & fetchall", "commit()"]},
        ],
        "Hindi": [
            {"id": "c12_hin_1", "title": "Aatmparichay & Ek Geet (Harivansh Rai Bachchan)", "hours": "1.5h", "weightage": "High", "topics": ["Kavya Saundarya", "Prem aur Virah Bhav"]},
            {"id": "c12_hin_2", "title": "Patang, Kavita ke Bahane & Camere mein Band Apahij", "hours": "1.5h", "weightage": "High", "topics": ["Alok Dhanwa", "Kunwar Narain", "Raghuvir Sahay"]},
            {"id": "c12_hin_3", "title": "Usha, Badal Rag & Kavitavali-Lakshman Murchha", "hours": "1.5h", "weightage": "High", "topics": ["Shamsher Bahadur Singh", "Nirala & Tulsidas"]},
            {"id": "c12_hin_4", "title": "Rubaiyan & Chhota Mera Khet / Bagulon ke Pankh", "hours": "1h", "weightage": "Medium", "topics": ["Firaq Gorakhpuri", "Umashankar Joshi"]},
            {"id": "c12_hin_5", "title": "Bhaktin & Bazar Darshan", "hours": "1.5h", "weightage": "High", "topics": ["Mahadevi Verma", "Jainendra Kumar"]},
            {"id": "c12_hin_6", "title": "Kale Megha Pani De & Pahalwan ki Dholak", "hours": "1.5h", "weightage": "High", "topics": ["Dharamvir Bharati", "Phanishwar Nath Renu"]},
            {"id": "c12_hin_7", "title": "Shirish ke Phool & Shram Vibhajan aur Jati Pratha", "hours": "1.5h", "weightage": "High", "topics": ["Hazari Prasad Dwivedi", "Dr. B.R. Ambedkar"]},
            {"id": "c12_hin_8", "title": "Vitan: Silver Wedding, Joojh & Ateet mein Dabe Paon", "hours": "2h", "weightage": "Very High", "topics": ["Yashodhar Babu", "Anand Yadav", "Mohenjodaro"]},
            {"id": "c12_hin_9", "title": "Abhivyakti aur Madhyam (Patrakarita & Rachnatmak Lekhan)", "hours": "2h", "weightage": "Very High", "topics": ["Print, TV, Radio Lekhan", "Feature, Alekh & Patrakariya Lekhan"]},
            {"id": "c12_hin_10", "title": "Apathit Gadyansh, Padyansh & Aupcharik Patra Lekhan", "hours": "1.5h", "weightage": "High", "topics": ["Bodh Prashna", "Prashasnik & Sampadakiya Patra"]},
        ],
    },
}


def _subjects_for_user(user: Optional[User]) -> tuple[int, List[str], List[str]]:
    student_class = user.student_class if user and user.student_class in (10, 12) else 10
    weak = list(user.weak_subjects or []) if user else []
    if user and user.subjects:
        enrolled = list(user.subjects)
    elif student_class == 10:
        enrolled = ["Mathematics", "Science", "Social Science", "English", "Hindi"]
    else:
        stream = (user.stream or "Science").lower() if user else "science"
        if "commerce" in stream:
            enrolled = ["Accountancy", "Business Studies", "Economics", "English"]
        elif "pcb" in stream or "bio" in stream:
            enrolled = ["Physics", "Chemistry", "Biology", "English"]
        else:
            enrolled = ["Mathematics", "Physics", "Chemistry", "English"]
    return student_class, enrolled, weak


_SUBJECT_ALIASES: Dict[str, str] = {
    "math": "Mathematics",
    "maths": "Mathematics",
    "sst": "Social Science",
    "social": "Social Science",
    "computer": "Computer Applications/IT",
    "information technology": "Computer Applications/IT",
    "it": "Computer Applications/IT",
    "informatics": "Computer Science",
    "cs": "Computer Science",
    "english": "English",
    "hindi": "Hindi",
    "sanskrit": "Sanskrit",
    "science": "Science",
    "physics": "Physics",
    "chemistry": "Chemistry",
    "biology": "Biology",
    "accountancy": "Accountancy",
    "accounts": "Accountancy",
    "business": "Business Studies",
    "economics": "Economics",
    "history": "History",
    "political": "Political Science",
    "civics": "Political Science",
    "geography": "Geography",
}


def _chapters_for_subject(student_class: int, subject_name: str) -> List[Dict[str, Any]]:
    cls_map = CURRICULUM_CATALOG.get(student_class, CURRICULUM_CATALOG[10])
    norm = subject_name.strip().lower()
    for key, chaps in cls_map.items():
        kl = key.lower()
        if kl == norm or (norm and norm in kl) or kl in norm:
            return chaps
    for token, canonical in _SUBJECT_ALIASES.items():
        if token in norm and canonical in cls_map:
            return cls_map[canonical]
    # Also check Computer Science <-> Computer Applications/IT across classes if needed
    if "computer" in norm or "informatics" in norm or norm == "it":
        for candidate in ("Computer Science", "Computer Applications/IT"):
            if candidate in cls_map:
                return cls_map[candidate]

    slug = subject_name.lower().replace(" ", "_").replace("/", "_")
    return [
        {"id": f"c{student_class}_{slug}_1", "title": f"Unit 1: Core Fundamentals of {subject_name}", "hours": "1.5h", "weightage": "High", "topics": ["Key Definitions", "NCERT Examples", "Board PYQs"]},
        {"id": f"c{student_class}_{slug}_2", "title": f"Unit 2: Foundational Concepts & Principles", "hours": "1.5h", "weightage": "High", "topics": ["Concept Clarity", "Terminology"]},
        {"id": f"c{student_class}_{slug}_3", "title": f"Unit 3: Key Theories & Analytical Methods", "hours": "2h", "weightage": "High", "topics": ["Derivations", "Core Principles"]},
        {"id": f"c{student_class}_{slug}_4", "title": f"Unit 4: Applied Concepts in {subject_name}", "hours": "2h", "weightage": "High", "topics": ["Real-World Examples", "Application Drills"]},
        {"id": f"c{student_class}_{slug}_5", "title": f"Unit 5: Intermediate Problem Solving", "hours": "1.5h", "weightage": "Medium", "topics": ["Structured Solutions", "Step-Marking"]},
        {"id": f"c{student_class}_{slug}_6", "title": f"Unit 6: Case-Based & Assertion Questions", "hours": "1.5h", "weightage": "High", "topics": ["Source-Based Passages", "Assertion-Reason"]},
        {"id": f"c{student_class}_{slug}_7", "title": f"Unit 7: Advanced Topics & Synthesis", "hours": "2h", "weightage": "High", "topics": ["Cross-Topic Connections", "HOTS Questions"]},
        {"id": f"c{student_class}_{slug}_8", "title": f"Unit 8: Diagrams, Formats & Presentation", "hours": "1.5h", "weightage": "Medium", "topics": ["Labelled Diagrams", "Answer Structure"]},
        {"id": f"c{student_class}_{slug}_9", "title": f"Unit 9: Previous Year Board Questions (PYQs)", "hours": "2h", "weightage": "Very High", "topics": ["5-Year PYQs", "Marking Scheme"]},
        {"id": f"c{student_class}_{slug}_10", "title": f"Unit 10: Full-Syllabus Revision & Mock Drill", "hours": "2h", "weightage": "Very High", "topics": ["Sample Paper Practice", "Time Management"]},
    ]


class ChapterProgressUpdate(BaseModel):
    subject: str
    chapter_title: str
    progress_percent: float
    is_weak: Optional[bool] = False


@router.get("/subjects")
def list_subjects(
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    student_class, enrolled, weak_subs = _subjects_for_user(current_user)
    progress_rows = []
    if current_user:
        progress_rows = db.query(ChapterProgress).filter(ChapterProgress.user_id == current_user.id).all()
    prog_by_chapter = {r.chapter_id: r.progress_percent for r in progress_rows}

    result = []
    for subj in enrolled:
        chapters = _chapters_for_subject(student_class, subj)
        enriched = []
        total_pct = 0.0
        for ch in chapters:
            pct = prog_by_chapter.get(ch["id"], 0.0)
            total_pct += pct
            enriched.append({
                **ch,
                "subject": subj,
                "progress": round(pct / 100.0, 2),
                "progress_percent": round(pct, 1),
                "is_weak": any(w.lower() == subj.lower() for w in weak_subs),
            })
        avg_pct = round(total_pct / len(chapters), 1) if chapters else 0.0
        result.append({
            "id": subj.lower().replace(" ", "_"),
            "name": subj,
            "student_class": student_class,
            "is_weak": any(w.lower() == subj.lower() for w in weak_subs),
            "chapter_count": len(chapters),
            "progress_percent": avg_pct,
            "chapters": enriched,
        })

    return {
        "student_class": student_class,
        "stream": current_user.stream if current_user else None,
        "weak_subjects": weak_subs,
        "study_plan": (current_user.study_plan or {}) if current_user else {},
        "subjects": result,
    }


@router.get("/subjects/{subject_id}/chapters")
def list_chapters(
    subject_id: str,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    student_class = current_user.student_class if current_user and current_user.student_class in (10, 12) else 10
    subj_name = subject_id.replace("_", " ").title()
    chapters = _chapters_for_subject(student_class, subj_name)

    prog_map = {}
    if current_user:
        rows = db.query(ChapterProgress).filter(ChapterProgress.user_id == current_user.id).all()
        prog_map = {r.chapter_id: r.progress_percent for r in rows}

    return {
        "subject": subj_name,
        "student_class": student_class,
        "chapters": [
            {**c, "progress_percent": prog_map.get(c["id"], 0.0)}
            for c in chapters
        ],
    }


@router.get("/chapters/{chapter_id}")
def get_chapter(chapter_id: str):
    for cls_num, subj_map in CURRICULUM_CATALOG.items():
        for subj, chaps in subj_map.items():
            for ch in chaps:
                if ch["id"] == chapter_id:
                    return {**ch, "subject": subj, "student_class": cls_num}
    raise HTTPException(status_code=404, detail="Chapter not found")


@router.get("/chapters/{chapter_id}/topics")
def get_chapter_topics(chapter_id: str):
    chapter = get_chapter(chapter_id)
    return {
        "chapter_id": chapter_id,
        "title": chapter["title"],
        "subject": chapter["subject"],
        "topics": [
            {"index": i + 1, "title": t, "estimated_minutes": 20}
            for i, t in enumerate(chapter.get("topics", []))
        ],
    }


@router.post("/chapters/{chapter_id}/progress")
def update_chapter_progress(
    chapter_id: str,
    payload: ChapterProgressUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pct = max(0.0, min(100.0, payload.progress_percent))
    status_str = "done" if pct >= 100.0 else ("in_progress" if pct > 0 else "not_started")

    row = (
        db.query(ChapterProgress)
        .filter(ChapterProgress.user_id == current_user.id, ChapterProgress.chapter_id == chapter_id)
        .first()
    )
    if not row:
        row = ChapterProgress(
            id=f"cp_{uuid.uuid4().hex[:12]}",
            user_id=current_user.id,
            subject=payload.subject,
            chapter_id=chapter_id,
            chapter_title=payload.chapter_title,
            progress_percent=pct,
            status=status_str,
            is_weak=bool(payload.is_weak),
        )
        db.add(row)
    else:
        row.progress_percent = pct
        row.status = status_str
        if payload.is_weak is not None:
            row.is_weak = payload.is_weak

    db.commit()
    db.refresh(row)
    return {
        "status": "updated",
        "chapter_id": row.chapter_id,
        "progress_percent": row.progress_percent,
        "chapter_status": row.status,
    }
