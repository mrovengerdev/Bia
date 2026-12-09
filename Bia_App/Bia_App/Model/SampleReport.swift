import Foundation

extension GeneticReport {
    /// Representative whole-genome report released on-device while there is no lab backend.
    /// Wording is informational: every measure and treatment is framed as something to discuss with a clinician.
    static func sample(releasedAt: Date) -> GeneticReport {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: releasedAt)
        let stamp = String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return GeneticReport(
            id: "RPT-\(stamp)",
            releasedAt: releasedAt,
            coverage: 31.0,
            variantsCalled: 4_200_000,
            findings: [
                Finding(
                    id: "F-01",
                    category: .cardiovascular,
                    title: "Inherited high cholesterol",
                    gene: "LDLR",
                    variant: "c.1775G>A (p.Gly592Glu)",
                    zygosity: "Heterozygous",
                    significance: .likelyPathogenic,
                    summary: "You carry one copy of a change in LDLR, the gene that helps your liver clear LDL (\"bad\") cholesterol from the blood. This change is linked to familial hypercholesterolemia, which can keep LDL high from birth even with a healthy diet. Found early, it is very manageable.",
                    likelihood: Likelihood(
                        yourRisk: 0.50,
                        populationRisk: 0.10,
                        explanation: "Without treatment, about half of people with this kind of LDLR change develop coronary heart disease by age 60, compared with about 1 in 10 people overall. Lowering LDL early brings this risk down substantially."
                    ),
                    preventiveMeasures: [
                        "Ask your clinician for a fasting lipid panel to see your current LDL level.",
                        "Discuss a heart-healthy eating pattern low in saturated fat, regular activity and not smoking.",
                        "Parents, siblings and children each have a 1 in 2 chance of sharing this change — consider letting them know so they can get tested.",
                    ],
                    potentialTreatments: [
                        "Statin therapy is the usual first option to discuss with your clinician.",
                        "If LDL stays high, add-on medicines such as ezetimibe or a PCSK9 inhibitor may be considered.",
                        "A referral to a lipid clinic or cardiologist can help tailor the plan.",
                    ]
                ),
                Finding(
                    id: "F-02",
                    category: .metabolic,
                    title: "Higher Alzheimer's disease risk",
                    gene: "APOE",
                    variant: "ε3/ε4",
                    zygosity: "Heterozygous",
                    significance: .elevatedRisk,
                    summary: "APOE helps carry fats and cholesterol around the body and brain. You have one copy of the ε4 version, which is common — about 1 in 4 people have it. It raises the chance of late-onset Alzheimer's disease, but most people with one copy never develop it.",
                    likelihood: Likelihood(
                        yourRisk: 0.23,
                        populationRisk: 0.11,
                        explanation: "Roughly 1 in 4 people with one ε4 copy develop Alzheimer's disease by age 85, compared with about 1 in 10 overall. This is a risk factor, not a diagnosis, and many other factors play a part."
                    ),
                    preventiveMeasures: [
                        "Discuss keeping blood pressure, blood sugar and cholesterol in a healthy range — these protect the brain as well as the heart.",
                        "Regular physical activity, good sleep and staying socially and mentally active are linked to healthier ageing.",
                        "Consider talking with a genetic counsellor about what this result means for you and your family.",
                    ],
                    potentialTreatments: [
                        "There is no treatment for carrying ε4 itself; ask your clinician whether routine memory checks make sense as you get older.",
                        "If memory symptoms ever appear, newer treatments may be options — ε4 status matters when choosing them, so share this result.",
                    ]
                ),
                Finding(
                    id: "F-03",
                    category: .cancer,
                    title: "No BRCA1 or BRCA2 variant found",
                    gene: "BRCA1 · BRCA2",
                    variant: "No variant detected",
                    zygosity: "—",
                    significance: .benign,
                    summary: "We read both BRCA genes in full and found no change known to raise the risk of breast, ovarian, prostate or pancreatic cancer. Your risk from these genes is about the same as the general population. Family history and other genes still matter.",
                    likelihood: nil,
                    preventiveMeasures: [
                        "Keep up the routine cancer screening recommended for your age and sex.",
                        "If close relatives have had breast, ovarian or pancreatic cancer, mention it to your clinician — other genes or factors may be involved.",
                    ],
                    potentialTreatments: [
                        "No treatment is needed based on this result.",
                    ]
                ),
                Finding(
                    id: "F-04",
                    category: .pharmacogenomics,
                    title: "Clopidogrel may not work well for you",
                    gene: "CYP2C19",
                    variant: "*2/*2",
                    zygosity: "Homozygous",
                    significance: .drugResponse,
                    summary: "CYP2C19 is a liver enzyme that switches on certain medicines. Both of your copies have reduced activity, so you are a \"poor metabolizer\". The heart medicine clopidogrel (Plavix) needs this enzyme to work and may protect you less. Some antidepressants and stomach-acid medicines are also affected.",
                    likelihood: nil,
                    preventiveMeasures: [
                        "Add this result to your medical record so it is seen before any new prescription.",
                        "Before starting clopidogrel, certain antidepressants (such as citalopram) or acid reducers (such as omeprazole), remind your prescriber or pharmacist.",
                        "Do not stop or change a medicine you already take without speaking to your clinician.",
                    ],
                    potentialTreatments: [
                        "If an antiplatelet medicine is ever needed, ask whether an alternative such as prasugrel or ticagrelor suits you.",
                        "For other affected medicines, your prescriber may adjust the dose or choose a different option.",
                    ]
                ),
                Finding(
                    id: "F-05",
                    category: .pharmacogenomics,
                    title: "Higher chance of muscle side effects on simvastatin",
                    gene: "SLCO1B1",
                    variant: "c.521T>C (rs4149056)",
                    zygosity: "Heterozygous",
                    significance: .drugResponse,
                    summary: "SLCO1B1 helps your liver take up statin medicines. You have one copy with decreased function, so some statins — simvastatin in particular — can build up in the blood and cause muscle aches or, rarely, muscle damage. This matters because a statin may be suggested for your LDLR finding.",
                    likelihood: Likelihood(
                        yourRisk: 0.03,
                        populationRisk: 0.006,
                        explanation: "On high-dose simvastatin, about 3 in 100 people with your result develop muscle problems, compared with fewer than 1 in 100 without it. Other statins or lower doses carry much less risk."
                    ),
                    preventiveMeasures: [
                        "Share this result with whoever prescribes a statin for you.",
                        "If you take a statin, report unexplained muscle pain, weakness or dark urine to your clinician promptly.",
                    ],
                    potentialTreatments: [
                        "Ask whether a statin less affected by SLCO1B1, such as rosuvastatin or pravastatin, or a lower dose suits you.",
                    ]
                ),
                Finding(
                    id: "F-06",
                    category: .carrier,
                    title: "Carrier for hereditary hemochromatosis",
                    gene: "HFE",
                    variant: "c.845G>A (p.Cys282Tyr)",
                    zygosity: "Heterozygous",
                    significance: .carrier,
                    summary: "You carry one copy of C282Y, the most common cause of hereditary hemochromatosis, a condition where the body stores too much iron. Carriers with one copy very rarely develop iron overload themselves. If a partner is also a carrier, each child has a 1 in 4 chance of inheriting two copies.",
                    likelihood: nil,
                    preventiveMeasures: [
                        "If you are planning a family, your partner may want to consider carrier testing.",
                        "Let blood relatives know — they may also be carriers.",
                        "Ask your clinician whether a one-time iron panel (ferritin and transferrin saturation) is worthwhile.",
                    ],
                    potentialTreatments: [
                        "No treatment is usually needed for carriers.",
                    ]
                ),
                Finding(
                    id: "F-07",
                    category: .metabolic,
                    title: "Common folate-processing variant",
                    gene: "MTHFR",
                    variant: "c.665C>T (C677T)",
                    zygosity: "Heterozygous",
                    significance: .benign,
                    summary: "You have one copy of C677T, a very common change carried by about 4 in 10 people. It slightly lowers the activity of an enzyme that processes folate. Current guidelines do not consider it a health risk on its own, and it does not change medical care.",
                    likelihood: nil,
                    preventiveMeasures: [
                        "A balanced diet with leafy greens, legumes and fortified grains provides the folate you need.",
                        "If you are planning a pregnancy, the standard folic acid recommendation applies — no special form is needed.",
                    ],
                    potentialTreatments: [
                        "No treatment is recommended based on this result.",
                    ]
                ),
            ]
        )
    }
}
