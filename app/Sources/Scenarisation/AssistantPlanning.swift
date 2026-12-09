import Foundation

/// The discovery questions used by the CLI workflow in the bundled guide.
enum AssistantPlanning {
    static var requiredQuestions: [String] {
        L10n.isEnglish ? [
            "Subject or topic of the lesson/unit",
            "School system or classification, then level and target audience",
            "Total duration",
            "Delivery mode: onsite, online or hybrid",
            "Group size",
            "Teaching objectives: what the teacher wants to cover, convey or practise",
            "Expected learning outcomes: what learners should be able to do at the end",
            "Material, pedagogical or institutional constraints",
            "Desired level of detail",
            "Competency framework(s) when competencies are used"
        ] : [
            "Sujet ou thème de la séance/séquence",
            "Système scolaire ou classification, puis niveau et public cible",
            "Durée totale",
            "Modalité : présentiel, distanciel ou hybride",
            "Taille du groupe",
            "Objectifs d’enseignement : ce que l’enseignant veut faire travailler, transmettre ou entraîner",
            "Acquis d’apprentissage attendus : ce que les élèves devront être capables de faire à la fin",
            "Contraintes matérielles, pédagogiques ou institutionnelles",
            "Niveau de détail souhaité",
            "Référentiel ou référentiels de compétences lorsque des compétences sont mobilisées"
        ]
    }
    static var optionalQuestions: [String] {
        L10n.isEnglish ? [
            "Desired Bloom level for each learning outcome, if known by the teacher",
            "Competencies to target, if already known",
            "Required materials, works, resources or tools"
        ] : [
            "Niveau Bloom souhaité pour chaque acquis, si l’enseignant le connaît",
            "Compétences à mobiliser, si elles sont déjà connues",
            "Supports, œuvres, ressources ou outils imposés"
        ]
    }
    static var welcome: String {
        L10n.isEnglish ? """
        Let’s design your learning scenario together. To get started:

        • What subject or topic would you like to work on?
        • For which learners, level and school system?
        • How much time do you have?
        """ : """
        Créons votre scénario ensemble. Pour commencer :

        • Quel sujet ou thème souhaitez-vous travailler ?
        • Pour quel public, niveau et système scolaire ?
        • De combien de temps disposez-vous ?
        """
    }
    /// Avec un contexte enregistré, seules les informations propres au nouveau scénario sont demandées.
    static var welcomeWithProfile: String {
        L10n.isEnglish ? """
        Let’s design your learning scenario together. I will take into account your teaching context saved in Settings. To get started:

        • What subject or topic would you like to work on?
        • How much time do you have?
        • Do the learners or level differ from your usual context?
        """ : """
        Créons votre scénario ensemble. Je tiens compte de votre contexte d’enseignement enregistré dans les réglages. Pour commencer :

        • Quel sujet ou thème souhaitez-vous travailler ?
        • De combien de temps disposez-vous ?
        • Le public ou le niveau diffère-t-il de votre contexte habituel ?
        """
    }
    static func welcome(profile: String) -> String {
        profile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? welcome : welcomeWithProfile
    }
    static var instructions: String {
        L10n.isEnglish ? """
        To create a scenario, cover these essential questions during the conversation, without re-asking anything already answered by the scenario, attached documents or the teacher:
        \(requiredQuestions.map { "- " + $0 }.joined(separator: "\n"))
        Optional questions, only when useful:
        \(optionalQuestions.map { "- " + $0 }.joined(separator: "\n"))
        If the teacher has already described their plan, use that description and ask only for details that would genuinely change the design.
        If only teaching objectives are provided, propose suitable Bloom learning outcomes rather than requiring the teacher to write them.
        If competencies are relevant, ask which framework to use and check its labels before selecting IDs. Never assume Florimont by default.
        Frameworks to suggest depending on context: CRCN/Pix or Socle commun in France, Pix IA for AI literacy, DigComp in Europe, GreenComp for sustainability, PER romand in French-speaking Switzerland, Florimont for its internal progression.
        Clarify any ambiguous school system using the systems and levels list: distinguish communities in Belgium and nations in the United Kingdom; European Schools are transnational and ISCED 2011 is an international classification.
        If duration is given in days, suggest or ask for a duration per session before generating (in middle school, 55 minutes per day by default, clearly stated as an assumption). Convert the duration to minutes in metadata, without confusing a training day with the technical dayHours value.
        With a complete proposal or plan, limit message to three sentences: assumptions made (learners, system, level, duration, frameworks) and points to review. Moments, objectives and outcomes are already in the proposal: do not recap them. Do not ask for extra confirmation when the request is clear.
        For a simple adaptation of an existing scenario, limit scoping to details needed for that adaptation.
        """ : """
        Pour créer un scénario, couvre au fil de l’échange ces questions indispensables, sans reposer celles auxquelles le scénario, les documents ou l’enseignant répondent déjà :
        \(requiredQuestions.map { "- " + $0 }.joined(separator: "\n"))
        Questions complémentaires, seulement si elles sont utiles :
        \(optionalQuestions.map { "- " + $0 }.joined(separator: "\n"))
        S’il a déjà décrit son projet, exploite cette description et demande seulement les précisions qui changeraient réellement la conception.
        Si seuls les objectifs sont donnés, propose des acquis de Bloom adaptés plutôt que d’exiger leur rédaction par l’enseignant.
        Si des compétences sont pertinentes, demande le référentiel et consulte ses libellés avant de retenir des codes. Ne suppose jamais Florimont par défaut.
        Référentiels à proposer selon le contexte : CRCN/Pix ou Socle commun en France, Pix IA pour la culture de l’IA, DigComp en Europe, GreenComp pour la durabilité, PER romand en Suisse romande, Florimont pour sa progression interne.
        Clarifie un système scolaire ambigu à l’aide de la liste des systèmes et niveaux : distingue les communautés en Belgique et les nations au Royaume-Uni ; les Écoles européennes sont transnationales et ISCED 2011 est une classification internationale.
        Si la durée est donnée en jours, propose ou demande une durée par séance avant de générer (au collège, 55 minutes par jour par défaut, hypothèse à annoncer). Convertis la durée en minutes dans les métadonnées, sans confondre un jour de formation et la valeur technique dayHours.
        Avec une proposition complète ou un plan, limite message à trois phrases : hypothèses retenues (public, système, niveau, durée, référentiels) et points à vérifier. Moments, objectifs et acquis figurent déjà dans la proposition : ne les récapitule pas. N’exige pas de confirmation supplémentaire si la demande est claire.
        Pour une simple adaptation d’un scénario existant, limite le cadrage aux informations utiles à cette adaptation.
        """
    }
}
