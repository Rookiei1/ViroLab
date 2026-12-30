import Foundation

enum VirusCatalog {
    static let all: [VirusSpec] = [
        influenzaA,
        sarsCov2,
        phageT4,
        hiv1,
        adenovirus,
        ebola,
        rabies,
        hbv
    ]

    static func spec(for id: VirusID) -> VirusSpec {
        all.first { $0.id == id } ?? influenzaA
    }

    // MARK: - 1. Influenza A (Free)
    static let influenzaA = VirusSpec(
        id: .influenzaA,
        isFree: true,
        morphology: .envelopedSphere,
        palette: VirusColorPalette(
            primaryHex: 0x26D8F0,
            secondaryHex: 0xFF9F1C,
            accentHex: 0x1B4965,
            coreHex: 0x72EFDD
        ),
        sizeLabel: "80–120 nm",
        genomeLabel: "8× ssRNA (-)",
        r0Label: "1.3–1.8",
        enveloped: true,
        nameKey: "virus.influenza_a.name",
        scientificName: "Alphainfluenzavirus influenzae",
        taglineKey: "virus.influenza_a.tagline",
        summaryKey: "virus.influenza_a.summary",
        transmissionKey: "virus.influenza_a.transmission",
        preventionKey: "virus.influenza_a.prevention",
        parts: [
            VirusPartSpec(
                id: "ha_spike",
                role: .surfacePrimary,
                colorHex: 0x26D8F0,
                nameKey: "part.influenza.ha.name",
                analogyKey: "part.influenza.ha.analogy",
                functionKey: "part.influenza.ha.func",
                targetDrugKey: "part.influenza.ha.drug"
            ),
            VirusPartSpec(
                id: "na_spike",
                role: .surfaceSecondary,
                colorHex: 0xFF9F1C,
                nameKey: "part.influenza.na.name",
                analogyKey: "part.influenza.na.analogy",
                functionKey: "part.influenza.na.func",
                targetDrugKey: "part.influenza.na.drug"
            ),
            VirusPartSpec(
                id: "lipid_envelope",
                role: .envelope,
                colorHex: 0x2A6F97,
                nameKey: "part.influenza.env.name",
                analogyKey: "part.influenza.env.analogy",
                functionKey: "part.influenza.env.func",
                targetDrugKey: "part.influenza.env.drug"
            ),
            VirusPartSpec(
                id: "rna_segments",
                role: .genome,
                colorHex: 0x72EFDD,
                nameKey: "part.influenza.rna.name",
                analogyKey: "part.influenza.rna.analogy",
                functionKey: "part.influenza.rna.func",
                targetDrugKey: "part.influenza.rna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.influenza.host",
            receptorKey: "mission.influenza.receptor",
            drugCounterKey: "mission.influenza.drug",
            invasionSpeed: 1.0,
            defenseWaves: 3,
            difficulty: 1,
            battleFactKeys: [
                "fact.influenza.1",
                "fact.influenza.2",
                "fact.influenza.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "flu_q1",
                promptKey: "quiz.influenza.q1",
                targetPartID: "ha_spike",
                hintKey: "quiz.influenza.q1.hint",
                explainKey: "quiz.influenza.q1.explain"
            ),
            VirusQuizQuestion(
                id: "flu_q2",
                promptKey: "quiz.influenza.q2",
                targetPartID: "na_spike",
                hintKey: "quiz.influenza.q2.hint",
                explainKey: "quiz.influenza.q2.explain"
            ),
            VirusQuizQuestion(
                id: "flu_q3",
                promptKey: "quiz.influenza.q3",
                targetPartID: "rna_segments",
                hintKey: "quiz.influenza.q3.hint",
                explainKey: "quiz.influenza.q3.explain"
            )
        ]
    )

    // MARK: - 2. SARS-CoV-2 (Free)
    static let sarsCov2 = VirusSpec(
        id: .sarsCov2,
        isFree: true,
        morphology: .envelopedSphere,
        palette: VirusColorPalette(
            primaryHex: 0xFF4D6D,
            secondaryHex: 0xFF8FA3,
            accentHex: 0x2B3A4A,
            coreHex: 0xFFD166
        ),
        sizeLabel: "60–140 nm",
        genomeLabel: "ssRNA (+)",
        r0Label: "3.0–10+",
        enveloped: true,
        nameKey: "virus.sars_cov_2.name",
        scientificName: "Betacoronavirus pandemicum",
        taglineKey: "virus.sars_cov_2.tagline",
        summaryKey: "virus.sars_cov_2.summary",
        transmissionKey: "virus.sars_cov_2.transmission",
        preventionKey: "virus.sars_cov_2.prevention",
        parts: [
            VirusPartSpec(
                id: "s_protein",
                role: .surfacePrimary,
                colorHex: 0xFF4D6D,
                nameKey: "part.covid.s.name",
                analogyKey: "part.covid.s.analogy",
                functionKey: "part.covid.s.func",
                targetDrugKey: "part.covid.s.drug"
            ),
            VirusPartSpec(
                id: "m_e_protein",
                role: .surfaceSecondary,
                colorHex: 0xFF8FA3,
                nameKey: "part.covid.me.name",
                analogyKey: "part.covid.me.analogy",
                functionKey: "part.covid.me.func",
                targetDrugKey: "part.covid.me.drug"
            ),
            VirusPartSpec(
                id: "lipid_envelope",
                role: .envelope,
                colorHex: 0x3D5A80,
                nameKey: "part.covid.env.name",
                analogyKey: "part.covid.env.analogy",
                functionKey: "part.covid.env.func",
                targetDrugKey: "part.covid.env.drug"
            ),
            VirusPartSpec(
                id: "n_rna_core",
                role: .genome,
                colorHex: 0xFFD166,
                nameKey: "part.covid.rna.name",
                analogyKey: "part.covid.rna.analogy",
                functionKey: "part.covid.rna.func",
                targetDrugKey: "part.covid.rna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.covid.host",
            receptorKey: "mission.covid.receptor",
            drugCounterKey: "mission.covid.drug",
            invasionSpeed: 1.15,
            defenseWaves: 3,
            difficulty: 1,
            battleFactKeys: [
                "fact.covid.1",
                "fact.covid.2",
                "fact.covid.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "cov_q1",
                promptKey: "quiz.covid.q1",
                targetPartID: "s_protein",
                hintKey: "quiz.covid.q1.hint",
                explainKey: "quiz.covid.q1.explain"
            ),
            VirusQuizQuestion(
                id: "cov_q2",
                promptKey: "quiz.covid.q2",
                targetPartID: "n_rna_core",
                hintKey: "quiz.covid.q2.hint",
                explainKey: "quiz.covid.q2.explain"
            ),
            VirusQuizQuestion(
                id: "cov_q3",
                promptKey: "quiz.covid.q3",
                targetPartID: "lipid_envelope",
                hintKey: "quiz.covid.q3.hint",
                explainKey: "quiz.covid.q3.explain"
            )
        ]
    )

    // MARK: - 3. Bacteriophage T4 (Free)
    static let phageT4 = VirusSpec(
        id: .phageT4,
        isFree: true,
        morphology: .complexFilamentous,
        palette: VirusColorPalette(
            primaryHex: 0x06D6A0,
            secondaryHex: 0x118AB2,
            accentHex: 0x073B4C,
            coreHex: 0xB5FF4D
        ),
        sizeLabel: "90×200 nm",
        genomeLabel: "Linear dsDNA",
        r0Label: "Bacteria Host",
        enveloped: false,
        nameKey: "virus.phage_t4.name",
        scientificName: "Tequatrovirus T4",
        taglineKey: "virus.phage_t4.tagline",
        summaryKey: "virus.phage_t4.summary",
        transmissionKey: "virus.phage_t4.transmission",
        preventionKey: "virus.phage_t4.prevention",
        parts: [
            VirusPartSpec(
                id: "icosa_head",
                role: .capsid,
                colorHex: 0x06D6A0,
                nameKey: "part.phage.head.name",
                analogyKey: "part.phage.head.analogy",
                functionKey: "part.phage.head.func",
                targetDrugKey: "part.phage.head.drug"
            ),
            VirusPartSpec(
                id: "tail_sheath",
                role: .apparatus,
                colorHex: 0x118AB2,
                nameKey: "part.phage.sheath.name",
                analogyKey: "part.phage.sheath.analogy",
                functionKey: "part.phage.sheath.func",
                targetDrugKey: "part.phage.sheath.drug"
            ),
            VirusPartSpec(
                id: "tail_fibers",
                role: .surfacePrimary,
                colorHex: 0x4CC9F0,
                nameKey: "part.phage.fibers.name",
                analogyKey: "part.phage.fibers.analogy",
                functionKey: "part.phage.fibers.func",
                targetDrugKey: "part.phage.fibers.drug"
            ),
            VirusPartSpec(
                id: "dna_payload",
                role: .genome,
                colorHex: 0xB5FF4D,
                nameKey: "part.phage.dna.name",
                analogyKey: "part.phage.dna.analogy",
                functionKey: "part.phage.dna.func",
                targetDrugKey: "part.phage.dna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.phage.host",
            receptorKey: "mission.phage.receptor",
            drugCounterKey: "mission.phage.drug",
            invasionSpeed: 1.25,
            defenseWaves: 3,
            difficulty: 2,
            battleFactKeys: [
                "fact.phage.1",
                "fact.phage.2",
                "fact.phage.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "t4_q1",
                promptKey: "quiz.phage.q1",
                targetPartID: "tail_sheath",
                hintKey: "quiz.phage.q1.hint",
                explainKey: "quiz.phage.q1.explain"
            ),
            VirusQuizQuestion(
                id: "t4_q2",
                promptKey: "quiz.phage.q2",
                targetPartID: "tail_fibers",
                hintKey: "quiz.phage.q2.hint",
                explainKey: "quiz.phage.q2.explain"
            ),
            VirusQuizQuestion(
                id: "t4_q3",
                promptKey: "quiz.phage.q3",
                targetPartID: "dna_payload",
                hintKey: "quiz.phage.q3.hint",
                explainKey: "quiz.phage.q3.explain"
            )
        ]
    )

    // MARK: - 4. HIV-1 (Pro)
    static let hiv1 = VirusSpec(
        id: .hiv1,
        isFree: false,
        morphology: .envelopedSphere,
        palette: VirusColorPalette(
            primaryHex: 0x9B5DE5,
            secondaryHex: 0xF15BB5,
            accentHex: 0x241638,
            coreHex: 0xFEE440
        ),
        sizeLabel: "100–120 nm",
        genomeLabel: "2× ssRNA (RT)",
        r0Label: "2–5 (Untreated)",
        enveloped: true,
        nameKey: "virus.hiv_1.name",
        scientificName: "Lentivirus humimdef1",
        taglineKey: "virus.hiv_1.tagline",
        summaryKey: "virus.hiv_1.summary",
        transmissionKey: "virus.hiv_1.transmission",
        preventionKey: "virus.hiv_1.prevention",
        parts: [
            VirusPartSpec(
                id: "gp120_spike",
                role: .surfacePrimary,
                colorHex: 0xF15BB5,
                nameKey: "part.hiv.gp120.name",
                analogyKey: "part.hiv.gp120.analogy",
                functionKey: "part.hiv.gp120.func",
                targetDrugKey: "part.hiv.gp120.drug"
            ),
            VirusPartSpec(
                id: "conical_capsid",
                role: .capsid,
                colorHex: 0x9B5DE5,
                nameKey: "part.hiv.capsid.name",
                analogyKey: "part.hiv.capsid.analogy",
                functionKey: "part.hiv.capsid.func",
                targetDrugKey: "part.hiv.capsid.drug"
            ),
            VirusPartSpec(
                id: "lipid_envelope",
                role: .envelope,
                colorHex: 0x482673,
                nameKey: "part.hiv.env.name",
                analogyKey: "part.hiv.env.analogy",
                functionKey: "part.hiv.env.func",
                targetDrugKey: "part.hiv.env.drug"
            ),
            VirusPartSpec(
                id: "rt_rna_core",
                role: .genome,
                colorHex: 0xFEE440,
                nameKey: "part.hiv.rt.name",
                analogyKey: "part.hiv.rt.analogy",
                functionKey: "part.hiv.rt.func",
                targetDrugKey: "part.hiv.rt.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.hiv.host",
            receptorKey: "mission.hiv.receptor",
            drugCounterKey: "mission.hiv.drug",
            invasionSpeed: 1.3,
            defenseWaves: 4,
            difficulty: 3,
            battleFactKeys: [
                "fact.hiv.1",
                "fact.hiv.2",
                "fact.hiv.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "hiv_q1",
                promptKey: "quiz.hiv.q1",
                targetPartID: "conical_capsid",
                hintKey: "quiz.hiv.q1.hint",
                explainKey: "quiz.hiv.q1.explain"
            ),
            VirusQuizQuestion(
                id: "hiv_q2",
                promptKey: "quiz.hiv.q2",
                targetPartID: "rt_rna_core",
                hintKey: "quiz.hiv.q2.hint",
                explainKey: "quiz.hiv.q2.explain"
            ),
            VirusQuizQuestion(
                id: "hiv_q3",
                promptKey: "quiz.hiv.q3",
                targetPartID: "gp120_spike",
                hintKey: "quiz.hiv.q3.hint",
                explainKey: "quiz.hiv.q3.explain"
            )
        ]
    )

    // MARK: - 5. Adenovirus (Pro)
    static let adenovirus = VirusSpec(
        id: .adenovirus,
        isFree: false,
        morphology: .nakedIcosahedral,
        palette: VirusColorPalette(
            primaryHex: 0x4361EE,
            secondaryHex: 0x4CC9F0,
            accentHex: 0x1D2D50,
            coreHex: 0xF72585
        ),
        sizeLabel: "70–90 nm",
        genomeLabel: "Linear dsDNA",
        r0Label: "2.0–4.0",
        enveloped: false,
        nameKey: "virus.adenovirus.name",
        scientificName: "Mastadenovirus",
        taglineKey: "virus.adenovirus.tagline",
        summaryKey: "virus.adenovirus.summary",
        transmissionKey: "virus.adenovirus.transmission",
        preventionKey: "virus.adenovirus.prevention",
        parts: [
            VirusPartSpec(
                id: "fiber_antenna",
                role: .surfacePrimary,
                colorHex: 0x4CC9F0,
                nameKey: "part.adeno.fiber.name",
                analogyKey: "part.adeno.fiber.analogy",
                functionKey: "part.adeno.fiber.func",
                targetDrugKey: "part.adeno.fiber.drug"
            ),
            VirusPartSpec(
                id: "penton_base",
                role: .surfaceSecondary,
                colorHex: 0x7209B7,
                nameKey: "part.adeno.penton.name",
                analogyKey: "part.adeno.penton.analogy",
                functionKey: "part.adeno.penton.func",
                targetDrugKey: "part.adeno.penton.drug"
            ),
            VirusPartSpec(
                id: "hexon_shell",
                role: .capsid,
                colorHex: 0x4361EE,
                nameKey: "part.adeno.hexon.name",
                analogyKey: "part.adeno.hexon.analogy",
                functionKey: "part.adeno.hexon.func",
                targetDrugKey: "part.adeno.hexon.drug"
            ),
            VirusPartSpec(
                id: "dsdna_core",
                role: .genome,
                colorHex: 0xF72585,
                nameKey: "part.adeno.dna.name",
                analogyKey: "part.adeno.dna.analogy",
                functionKey: "part.adeno.dna.func",
                targetDrugKey: "part.adeno.dna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.adeno.host",
            receptorKey: "mission.adeno.receptor",
            drugCounterKey: "mission.adeno.drug",
            invasionSpeed: 1.2,
            defenseWaves: 3,
            difficulty: 2,
            battleFactKeys: [
                "fact.adeno.1",
                "fact.adeno.2",
                "fact.adeno.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "adeno_q1",
                promptKey: "quiz.adeno.q1",
                targetPartID: "fiber_antenna",
                hintKey: "quiz.adeno.q1.hint",
                explainKey: "quiz.adeno.q1.explain"
            ),
            VirusQuizQuestion(
                id: "adeno_q2",
                promptKey: "quiz.adeno.q2",
                targetPartID: "hexon_shell",
                hintKey: "quiz.adeno.q2.hint",
                explainKey: "quiz.adeno.q2.explain"
            ),
            VirusQuizQuestion(
                id: "adeno_q3",
                promptKey: "quiz.adeno.q3",
                targetPartID: "dsdna_core",
                hintKey: "quiz.adeno.q3.hint",
                explainKey: "quiz.adeno.q3.explain"
            )
        ]
    )

    // MARK: - 6. Ebola Virus (Pro)
    static let ebola = VirusSpec(
        id: .ebola,
        isFree: false,
        morphology: .complexFilamentous,
        palette: VirusColorPalette(
            primaryHex: 0xFB5607,
            secondaryHex: 0xFFBE0B,
            accentHex: 0x3A1708,
            coreHex: 0xFF006E
        ),
        sizeLabel: "80×970 nm",
        genomeLabel: "ssRNA (-)",
        r0Label: "1.5–2.5",
        enveloped: true,
        nameKey: "virus.ebola.name",
        scientificName: "Orthoebolavirus zairense",
        taglineKey: "virus.ebola.tagline",
        summaryKey: "virus.ebola.summary",
        transmissionKey: "virus.ebola.transmission",
        preventionKey: "virus.ebola.prevention",
        parts: [
            VirusPartSpec(
                id: "gp_trimers",
                role: .surfacePrimary,
                colorHex: 0xFFBE0B,
                nameKey: "part.ebola.gp.name",
                analogyKey: "part.ebola.gp.analogy",
                functionKey: "part.ebola.gp.func",
                targetDrugKey: "part.ebola.gp.drug"
            ),
            VirusPartSpec(
                id: "filament_envelope",
                role: .envelope,
                colorHex: 0xFB5607,
                nameKey: "part.ebola.env.name",
                analogyKey: "part.ebola.env.analogy",
                functionKey: "part.ebola.env.func",
                targetDrugKey: "part.ebola.env.drug"
            ),
            VirusPartSpec(
                id: "vp40_matrix",
                role: .capsid,
                colorHex: 0xD90429,
                nameKey: "part.ebola.vp40.name",
                analogyKey: "part.ebola.vp40.analogy",
                functionKey: "part.ebola.vp40.func",
                targetDrugKey: "part.ebola.vp40.drug"
            ),
            VirusPartSpec(
                id: "helical_nucleocapsid",
                role: .genome,
                colorHex: 0xFF006E,
                nameKey: "part.ebola.rna.name",
                analogyKey: "part.ebola.rna.analogy",
                functionKey: "part.ebola.rna.func",
                targetDrugKey: "part.ebola.rna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.ebola.host",
            receptorKey: "mission.ebola.receptor",
            drugCounterKey: "mission.ebola.drug",
            invasionSpeed: 1.35,
            defenseWaves: 4,
            difficulty: 3,
            battleFactKeys: [
                "fact.ebola.1",
                "fact.ebola.2",
                "fact.ebola.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "ebola_q1",
                promptKey: "quiz.ebola.q1",
                targetPartID: "gp_trimers",
                hintKey: "quiz.ebola.q1.hint",
                explainKey: "quiz.ebola.q1.explain"
            ),
            VirusQuizQuestion(
                id: "ebola_q2",
                promptKey: "quiz.ebola.q2",
                targetPartID: "vp40_matrix",
                hintKey: "quiz.ebola.q2.hint",
                explainKey: "quiz.ebola.q2.explain"
            ),
            VirusQuizQuestion(
                id: "ebola_q3",
                promptKey: "quiz.ebola.q3",
                targetPartID: "helical_nucleocapsid",
                hintKey: "quiz.ebola.q3.hint",
                explainKey: "quiz.ebola.q3.explain"
            )
        ]
    )

    // MARK: - 7. Rabies Virus (Pro)
    static let rabies = VirusSpec(
        id: .rabies,
        isFree: false,
        morphology: .complexFilamentous,
        palette: VirusColorPalette(
            primaryHex: 0xE63946,
            secondaryHex: 0xA8DADC,
            accentHex: 0x1D3557,
            coreHex: 0xF1FAEE
        ),
        sizeLabel: "75×180 nm",
        genomeLabel: "ssRNA (-)",
        r0Label: "Bite Vector",
        enveloped: true,
        nameKey: "virus.rabies.name",
        scientificName: "Lyssavirus rabies",
        taglineKey: "virus.rabies.tagline",
        summaryKey: "virus.rabies.summary",
        transmissionKey: "virus.rabies.transmission",
        preventionKey: "virus.rabies.prevention",
        parts: [
            VirusPartSpec(
                id: "g_glycoprotein",
                role: .surfacePrimary,
                colorHex: 0xE63946,
                nameKey: "part.rabies.g.name",
                analogyKey: "part.rabies.g.analogy",
                functionKey: "part.rabies.g.func",
                targetDrugKey: "part.rabies.g.drug"
            ),
            VirusPartSpec(
                id: "bullet_envelope",
                role: .envelope,
                colorHex: 0x457B9D,
                nameKey: "part.rabies.env.name",
                analogyKey: "part.rabies.env.analogy",
                functionKey: "part.rabies.env.func",
                targetDrugKey: "part.rabies.env.drug"
            ),
            VirusPartSpec(
                id: "m_matrix_layer",
                role: .capsid,
                colorHex: 0xA8DADC,
                nameKey: "part.rabies.m.name",
                analogyKey: "part.rabies.m.analogy",
                functionKey: "part.rabies.m.func",
                targetDrugKey: "part.rabies.m.drug"
            ),
            VirusPartSpec(
                id: "rnp_coil",
                role: .genome,
                colorHex: 0xFFD166,
                nameKey: "part.rabies.rnp.name",
                analogyKey: "part.rabies.rnp.analogy",
                functionKey: "part.rabies.rnp.func",
                targetDrugKey: "part.rabies.rnp.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.rabies.host",
            receptorKey: "mission.rabies.receptor",
            drugCounterKey: "mission.rabies.drug",
            invasionSpeed: 1.25,
            defenseWaves: 4,
            difficulty: 3,
            battleFactKeys: [
                "fact.rabies.1",
                "fact.rabies.2",
                "fact.rabies.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "rabies_q1",
                promptKey: "quiz.rabies.q1",
                targetPartID: "g_glycoprotein",
                hintKey: "quiz.rabies.q1.hint",
                explainKey: "quiz.rabies.q1.explain"
            ),
            VirusQuizQuestion(
                id: "rabies_q2",
                promptKey: "quiz.rabies.q2",
                targetPartID: "rnp_coil",
                hintKey: "quiz.rabies.q2.hint",
                explainKey: "quiz.rabies.q2.explain"
            ),
            VirusQuizQuestion(
                id: "rabies_q3",
                promptKey: "quiz.rabies.q3",
                targetPartID: "bullet_envelope",
                hintKey: "quiz.rabies.q3.hint",
                explainKey: "quiz.rabies.q3.explain"
            )
        ]
    )

    // MARK: - 8. Hepatitis B Virus (Pro)
    static let hbv = VirusSpec(
        id: .hbv,
        isFree: false,
        morphology: .envelopedSphere,
        palette: VirusColorPalette(
            primaryHex: 0xF4A261,
            secondaryHex: 0xE76F51,
            accentHex: 0x264653,
            coreHex: 0x2A9D8F
        ),
        sizeLabel: "42 nm",
        genomeLabel: "Partial dsDNA",
        r0Label: "Blood/Fluid",
        enveloped: true,
        nameKey: "virus.hbv.name",
        scientificName: "Orthohepadnavirus hominoidei",
        taglineKey: "virus.hbv.tagline",
        summaryKey: "virus.hbv.summary",
        transmissionKey: "virus.hbv.transmission",
        preventionKey: "virus.hbv.prevention",
        parts: [
            VirusPartSpec(
                id: "hbsag_surface",
                role: .surfacePrimary,
                colorHex: 0xF4A261,
                nameKey: "part.hbv.hbsag.name",
                analogyKey: "part.hbv.hbsag.analogy",
                functionKey: "part.hbv.hbsag.func",
                targetDrugKey: "part.hbv.hbsag.drug"
            ),
            VirusPartSpec(
                id: "dane_envelope",
                role: .envelope,
                colorHex: 0x264653,
                nameKey: "part.hbv.env.name",
                analogyKey: "part.hbv.env.analogy",
                functionKey: "part.hbv.env.func",
                targetDrugKey: "part.hbv.env.drug"
            ),
            VirusPartSpec(
                id: "hbcag_core",
                role: .capsid,
                colorHex: 0xE76F51,
                nameKey: "part.hbv.core.name",
                analogyKey: "part.hbv.core.analogy",
                functionKey: "part.hbv.core.func",
                targetDrugKey: "part.hbv.core.drug"
            ),
            VirusPartSpec(
                id: "rcdna_ring",
                role: .genome,
                colorHex: 0x2A9D8F,
                nameKey: "part.hbv.dna.name",
                analogyKey: "part.hbv.dna.analogy",
                functionKey: "part.hbv.dna.func",
                targetDrugKey: "part.hbv.dna.drug"
            )
        ],
        mission: VirusMissionSpec(
            hostCellKey: "mission.hbv.host",
            receptorKey: "mission.hbv.receptor",
            drugCounterKey: "mission.hbv.drug",
            invasionSpeed: 1.15,
            defenseWaves: 4,
            difficulty: 2,
            battleFactKeys: [
                "fact.hbv.1",
                "fact.hbv.2",
                "fact.hbv.3"
            ]
        ),
        dissectionChallenges: [
            VirusQuizQuestion(
                id: "hbv_q1",
                promptKey: "quiz.hbv.q1",
                targetPartID: "hbsag_surface",
                hintKey: "quiz.hbv.q1.hint",
                explainKey: "quiz.hbv.q1.explain"
            ),
            VirusQuizQuestion(
                id: "hbv_q2",
                promptKey: "quiz.hbv.q2",
                targetPartID: "rcdna_ring",
                hintKey: "quiz.hbv.q2.hint",
                explainKey: "quiz.hbv.q2.explain"
            ),
            VirusQuizQuestion(
                id: "hbv_q3",
                promptKey: "quiz.hbv.q3",
                targetPartID: "hbcag_core",
                hintKey: "quiz.hbv.q3.hint",
                explainKey: "quiz.hbv.q3.explain"
            )
        ]
    )
}
