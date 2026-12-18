import Foundation

// MARK: - Contenu commun aux exports Moodle

/// Cours Moodle tiré d’un scénario, comme sur le site : une section par moment et une page de consignes par activité.
/// L’export enseignant ajoute des fiches enseignant (informations du scénario, du moment et des activités, notes comprises).
struct MoodleCourse {
    struct Page { let title: String; let body: String }
    struct Section {
        let number: Int
        let title: String
        var name: String { "\(number). \(title)" }
        /// Fiche enseignant du moment ; vide dans l’export élève.
        let guide: String
        let activities: [Page]
    }

    let full: Bool
    let title: String
    /// Fiche enseignant du scénario ; vide dans l’export élève.
    let guide: String
    let sections: [Section]

    struct EmptyError: LocalizedError {
        var errorDescription: String? { L10n.tr("Sélectionnez au moins un moment pour ce format.") }
    }

    /// `scenario` est déjà réduit aux moments choisis (et, pour les élèves, aux consignes).
    init(_ scenario: Scenario, students: Bool) throws {
        guard !scenario.moments.isEmpty else { throw EmptyError() }
        let content = ExportContent(scenario, students: students)
        full = !students
        title = scenario.name.isEmpty ? L10n.tr("Scénario pédagogique") : scenario.name
        guide = students ? "" : Self.fields(
            content.sections.map { ($0.title, Self.html($0.markdown)) }
            + [(L10n.tr("Acquis d’apprentissage"), content.outcomes.isEmpty ? "" : "<ul>" + content.outcomes.map { "<li>\(RichText.inline($0))</li>" }.joined() + "</ul>")]
            + content.facts.map { ($0.label, RichText.escape($0.value)) })
        sections = content.parts.map { part in
            let titles = part.steps.map { "\($0.number) \($0.title.isEmpty ? L10n.tr("Activité") : $0.title)" }
            var guide = ""
            if !students {
                guide = Self.fields([(L10n.tr("Objectifs"), Self.html(part.objectives)),
                                     (L10n.tr("Intentions pédagogiques"), Self.html(part.intentions)),
                                     (L10n.tr("Notes de l’enseignant"), Self.html(part.notes))])
                guide += zip(part.steps, titles).map { step, title in
                    "<h3>\(RichText.escape(title))</h3>" + Self.fields(
                        [(L10n.tr("Type d’apprentissage"), RichText.escape(step.typeLabel))]
                        + step.facts.map { ($0.label, RichText.escape($0.value)) }
                        + [(L10n.tr("Compétences"), RichText.escape(step.competencies.joined(separator: ", "))),
                           (L10n.tr("Description"), Self.html(step.description)),
                           (L10n.tr("Notes"), Self.html(step.notes))])
                }.joined()
            }
            return Section(number: part.number, title: part.title, guide: guide,
                           activities: zip(part.steps, titles).map { Page(title: $1, body: Self.html($0.instructions)) })
        }
    }

    /// Markdown rendu comme sur le site ; dans le cours, les liens s’ouvrent dans un nouvel onglet.
    static func html(_ markdown: String) -> String {
        RichText.html(markdown).replacingOccurrences(of: "<a href=", with: "<a target=\"_blank\" rel=\"noopener noreferrer\" href=")
    }

    /// Liste de définitions ; les champs vides sont omis.
    static func fields(_ fields: [(String, String)]) -> String {
        let rows = fields.filter { !$0.1.isEmpty }.map { "<dt><strong>\(RichText.escape($0.0))</strong></dt><dd>\($0.1)</dd>" }
        return rows.isEmpty ? "" : "<dl>" + rows.joined() + "</dl>"
    }

    static func guideTitle(_ title: String) -> String { "\(L10n.tr("Fiche enseignant")) — \(title)" }
}

// MARK: - Common Cartridge 1.1

/// Paquet IMS Common Cartridge 1.1 (.imscc), restaurable dans Moodle et reconnu par d’autres plateformes.
/// Les fiches enseignant sont marquées `Instructor` : leur visibilité dépend de la plateforme.
enum ExportCommonCartridge {
    private static func x(_ text: String) -> String { ScenarioExporter.xml(text) }

    static func document(_ course: MoodleCourse) -> Data {
        let language = L10n.language
        var resources: [String] = []
        var files: [(String, String)] = []

        func page(_ id: String, _ title: String, _ body: String, role: String) -> String {
            let path = "web_resources/\(id).html"
            files.append((path, """
            <!doctype html>
            <html lang="\(language)"><head><meta charset="utf-8"><title>\(RichText.escape(title))</title></head>
            <body>\(body.isEmpty ? "<p>\(RichText.escape(title))</p>" : body)</body></html>
            """))
            resources.append("""
            <resource identifier="res_\(id)" type="webcontent" href="\(path)">
                  <metadata><lomr:lom><lomr:educational><lomr:intendedEndUserRole>
                    <lomr:source>IMSGLC_CC_Rolesv1p1</lomr:source><lomr:value>\(role)</lomr:value>
                  </lomr:intendedEndUserRole></lomr:educational></lomr:lom></metadata>
                  <file href="\(path)"/>
                </resource>
            """)
            return "<item identifier=\"item_\(id)\" identifierref=\"res_\(id)\"><title>\(x(title))</title></item>"
        }

        let sections = course.sections.enumerated().map { position, section in
            var pages: [String] = []
            if course.full {
                if position == 0 { pages.append(page("course", MoodleCourse.guideTitle(course.title), course.guide, role: "Instructor")) }
                if !section.guide.isEmpty {
                    pages.append(page("guide_\(section.number)", MoodleCourse.guideTitle(section.title), section.guide, role: "Instructor"))
                }
            }
            for (index, activity) in section.activities.enumerated() {
                pages.append(page("activity_\(section.number)_\(index + 1)", activity.title, activity.body, role: "Learner"))
            }
            if section.activities.isEmpty { pages.append(page("moment_\(section.number)", section.title, "", role: "Learner")) }
            return "<item identifier=\"section_\(section.number)\"><title>\(x(section.name))</title>\(pages.joined(separator: "\n"))</item>"
        }

        let manifest = """
        <?xml version="1.0" encoding="UTF-8"?>
        <manifest xmlns="http://www.imsglobal.org/xsd/imsccv1p1/imscp_v1p1" identifier="scenarisation"
          xmlns:lomm="http://ltsc.ieee.org/xsd/imsccv1p1/LOM/manifest"
          xmlns:lomr="http://ltsc.ieee.org/xsd/imsccv1p1/LOM/resource">
          <metadata>
            <schema>IMS Common Cartridge</schema><schemaversion>1.1.0</schemaversion>
            <lomm:lom><lomm:general><lomm:title><lomm:string language="\(language)">\(x(course.title))</lomm:string></lomm:title></lomm:general></lomm:lom>
          </metadata>
          <organizations><organization identifier="org" structure="rooted-hierarchy">
            <item identifier="root">\(sections.joined(separator: "\n"))</item>
          </organization></organizations>
          <resources>\(resources.joined(separator: "\n"))</resources>
        </manifest>
        """
        return StoredZip.archive([("imsmanifest.xml", manifest)] + files)
    }
}

// MARK: - Sauvegarde Moodle

/// Sauvegarde Moodle (.mbz) sans données d’utilisateurs, calquée sur celles que produit Moodle.
/// Annoncer la 4.1 LTS évite l’avertissement « sauvegarde plus récente que le site » à partir de cette version.
/// Les fiches enseignant sont masquées aux élèves ; les consignes restent visibles.
enum ExportMoodleBackup {
    static let version = "2022112800"
    static let release = "4.1"
    private static let null = "$@NULL@$"
    private static let emptyRoles = "<roles>\n  <role_overrides>\n  </role_overrides>\n  <role_assignments>\n  </role_assignments>\n</roles>"
    private static let emptyFilters = "<filters>\n  <filter_actives>\n  </filter_actives>\n  <filter_configs>\n  </filter_configs>\n</filters>"
    private static let emptyGradeHistory = "<grade_history>\n  <grade_grades>\n  </grade_grades>\n</grade_history>"

    private static func x(_ text: String) -> String { ScenarioExporter.xml(text) }

    /// Moodle limite les noms de section et de page à 255 caractères dans ses versions 4.x.
    private static func clip(_ text: String, _ length: Int) -> String { String(text.prefix(length)) }

    /// Valeur d’un champ : nil s’écrit `$@NULL@$`, comme dans les sauvegardes de Moodle.
    private enum Value { case text(String), null }
    private static func fields(_ fields: KeyValuePairs<String, Value>, indent: String) -> String {
        fields.map { name, value in
            switch value {
            case .text(let text): "\(indent)<\(name)>\(x(text))</\(name)>"
            case .null: "\(indent)<\(name)>\(null)</\(name)>"
            }
        }.joined(separator: "\n")
    }

    private struct SectionEntry { let id: Int; let number: Int; let name: String?; var modules: [Int] = [] }
    private struct Activity { let id: Int; let section: Int; let sectionNumber: Int; let name: String; let content: String; let visible: Int }

    static func document(_ course: MoodleCourse, date: Date = Date()) -> Data {
        let time = String(Int(date.timeIntervalSince1970))
        let startDate = String(Int(date.timeIntervalSince1970 / 86_400) * 86_400)
        let fullName = clip(course.title, 254), shortName = clip(course.title, 100)
        let filename = "scenarisation.mbz"
        var sections: [SectionEntry] = []
        var activities: [Activity] = []
        var files: [(String, String)] = []
        func xml(_ name: String, _ body: String) {
            files.append((name, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n\(body)\n"))
        }
        func addSection(_ name: String?) -> Int {
            sections.append(SectionEntry(id: sections.count + 1, number: sections.count, name: name))
            return sections.count - 1
        }
        func addPage(_ section: Int, _ name: String, _ content: String, visible: Bool) {
            let id = activities.count + 1
            activities.append(Activity(id: id, section: sections[section].id, sectionNumber: sections[section].number,
                                       name: clip(name, 255), content: content, visible: visible ? 1 : 0))
            sections[section].modules.append(id)
        }

        let general = addSection(nil)
        if !course.guide.isEmpty { addPage(general, MoodleCourse.guideTitle(course.title), course.guide, visible: false) }
        for moment in course.sections {
            let section = addSection(clip(moment.name, 255))
            if !moment.guide.isEmpty { addPage(section, MoodleCourse.guideTitle(moment.title), moment.guide, visible: false) }
            for activity in moment.activities { addPage(section, activity.title, activity.body, visible: true) }
        }

        func setting(_ level: String, _ owner: String?, _ name: String, _ value: String) -> String {
            "      <setting>\n        <level>\(level)</level>" + (owner.map { "\n        <\(level)>\($0)</\(level)>" } ?? "")
                + "\n        <name>\(x(name))</name>\n        <value>\(x(value))</value>\n      </setting>"
        }
        let rootSettings: KeyValuePairs<String, String> = [
            "filename": filename, "imscc11": "0", "users": "0", "anonymize": "0", "role_assignments": "0", "activities": "1",
            "blocks": "1", "files": "1", "filters": "1", "comments": "0", "badges": "1", "calendarevents": "1",
            "userscompletion": "0", "logs": "0", "grade_histories": "0", "groups": "1", "competencies": "1", "customfield": "1",
            "contentbankcontent": "1", "xapistate": "0", "legacyfiles": "1"]
        let settings = rootSettings.map { setting("root", nil, $0.key, $0.value) } + sections.flatMap { section -> [String] in
            let key = "section_\(section.id)"
            return [setting("section", key, "\(key)_included", "1"), setting("section", key, "\(key)_userinfo", "0")]
                + section.modules.flatMap { id in
                    [setting("activity", "page_\(id)", "page_\(id)_included", "1"), setting("activity", "page_\(id)", "page_\(id)_userinfo", "0")]
                }
        }

        let information = fields([
            "name": .text(filename), "moodle_version": .text(version), "moodle_release": .text("\(release) (Build: 20221128)"),
            "backup_version": .text(version), "backup_release": .text(release), "backup_date": .text(time),
            "mnet_remoteusers": .text("0"), "include_files": .text("1"), "include_file_references_to_external_content": .text("0"),
            "original_wwwroot": .text("https://scenarisation.eu"), "original_site_identifier_hash": .text("4e3d573d2260a524f7d719d536642a7f"),
            "original_course_id": .text("2"), "original_course_format": .text("topics"), "original_course_fullname": .text(fullName),
            "original_course_shortname": .text(shortName), "original_course_startdate": .text(startDate), "original_course_enddate": .text("0"),
            "original_course_contextid": .text("2"), "original_system_contextid": .text("1")], indent: "    ")
        let activityList = activities.map { activity in
            "        <activity>\n" + fields([
                "moduleid": .text(String(activity.id)), "sectionid": .text(String(activity.section)), "modulename": .text("page"),
                "title": .text(activity.name), "directory": .text("activities/page_\(activity.id)"), "insubsection": .text("")],
                indent: "          ") + "\n        </activity>"
        }.joined(separator: "\n")
        let sectionList = sections.map { section in
            "        <section>\n" + fields([
                "sectionid": .text(String(section.id)), "title": .text(section.name ?? String(section.number)),
                "directory": .text("sections/section_\(section.id)"), "parentcmid": .text(""), "modname": .text("")],
                indent: "          ") + "\n        </section>"
        }.joined(separator: "\n")

        xml("moodle_backup.xml", """
        <moodle_backup>
          <information>
        \(information)
            <details>
              <detail backup_id="36773a247937616de883246d7d6ffc46">
                <type>course</type>
                <format>moodle2</format>
                <interactive>1</interactive>
                <mode>10</mode>
                <execution>1</execution>
                <executiontime>0</executiontime>
              </detail>
            </details>
            <contents>
              <activities>
        \(activityList)
              </activities>
              <sections>
        \(sectionList)
              </sections>
              <course>
                <courseid>2</courseid>
                <title>\(x(shortName))</title>
                <directory>course</directory>
              </course>
            </contents>
            <settings>
        \(settings.joined(separator: "\n"))
            </settings>
          </information>
        </moodle_backup>
        """)

        let courseFormatOptions = [("hiddensections", "1"), ("coursedisplay", "0")].map { name, value in
            "    <courseformatoption>\n" + fields(["format": .text("topics"), "sectionid": .text("0"), "name": .text(name), "value": .text(value)],
                                                   indent: "      ") + "\n    </courseformatoption>"
        }.joined(separator: "\n")
        xml("course/course.xml", """
        <course id="2" contextid="2">
        \(fields([
            "shortname": .text(shortName), "fullname": .text(fullName), "idnumber": .text(""), "summary": .text(""),
            "summaryformat": .text("1"), "format": .text("topics"), "showgrades": .text("1"), "newsitems": .text("0"),
            "startdate": .text(startDate), "enddate": .text("0"), "marker": .text("0"), "maxbytes": .text("0"), "legacyfiles": .text("0"),
            "showreports": .text("0"), "visible": .text("1"), "groupmode": .text("0"), "groupmodeforce": .text("0"),
            "defaultgroupingid": .text("0"), "lang": .text(""), "theme": .text(""), "timecreated": .text(time), "timemodified": .text(time),
            "requested": .text("0"), "showactivitydates": .text("0"), "showcompletionconditions": .text("1"), "pdfexportfont": .null,
            "enablecompletion": .text("1"), "completionnotify": .text("0"), "enableaitools": .null], indent: "  "))
          <category id="1">
            <name>Scénarisation</name>
            <description>\(null)</description>
          </category>
          <tags>
          </tags>
          <customfields>
          </customfields>
          <courseformatoptions>
        \(courseFormatOptions)
          </courseformatoptions>
        </course>
        """)
        xml("course/inforef.xml", "<inforef>\n</inforef>")
        xml("course/roles.xml", emptyRoles)
        xml("course/enrolments.xml", "<enrolments>\n  <enrols>\n  </enrols>\n</enrolments>")
        xml("course/filters.xml", emptyFilters)
        xml("course/calendar.xml", "<events>\n</events>")
        xml("course/competencies.xml", "<course_competencies>\n  <competencies>\n  </competencies>\n  <user_competencies>\n  </user_competencies>\n</course_competencies>")
        xml("course/completiondefaults.xml", "<course_completion_defaults>\n</course_completion_defaults>")
        xml("course/contentbank.xml", "<contents>\n</contents>")

        for section in sections {
            let directory = "sections/section_\(section.id)"
            xml("\(directory)/section.xml", "<section id=\"\(section.id)\">\n" + fields([
                "number": .text(String(section.number)), "name": section.name.map(Value.text) ?? .null, "summary": .text(""),
                "summaryformat": .text("1"), "sequence": .text(section.modules.map(String.init).joined(separator: ",")),
                "visible": .text("1"), "availabilityjson": .null, "component": .null, "itemid": .null, "timemodified": .text(time)],
                indent: "  ") + "\n</section>")
            xml("\(directory)/inforef.xml", "<inforef>\n</inforef>")
        }

        for activity in activities {
            let directory = "activities/page_\(activity.id)"
            xml("\(directory)/module.xml", "<module id=\"\(activity.id)\" version=\"\(version)\">\n" + fields([
                "modulename": .text("page"), "sectionid": .text(String(activity.section)), "sectionnumber": .text(String(activity.sectionNumber)),
                "idnumber": .text(""), "added": .text(time), "score": .text("0"), "indent": .text("0"), "visible": .text(String(activity.visible)),
                "visibleoncoursepage": .text("1"), "visibleold": .text(String(activity.visible)), "groupmode": .text("0"),
                "groupingid": .text("0"), "completion": .text("0"), "completiongradeitemnumber": .null, "completionpassgrade": .text("0"),
                "completionview": .text("0"), "completionexpected": .text("0"), "availability": .null, "showdescription": .text("0"),
                "downloadcontent": .text("1"), "lang": .text("")], indent: "  ") + "\n  <tags>\n  </tags>\n</module>")
            xml("\(directory)/page.xml", "<activity id=\"\(activity.id)\" moduleid=\"\(activity.id)\" modulename=\"page\" contextid=\"\(100 + activity.id)\">\n  <page id=\"\(activity.id)\">\n" + fields([
                "name": .text(activity.name), "intro": .text(""), "introformat": .text("1"), "content": .text(activity.content),
                "contentformat": .text("1"), "legacyfiles": .text("0"), "legacyfileslast": .null, "display": .text("5"),
                "displayoptions": .text("a:2:{s:10:\"printintro\";s:1:\"0\";s:17:\"printlastmodified\";s:1:\"1\";}"),
                "revision": .text("1"), "timemodified": .text(time)], indent: "    ") + "\n  </page>\n</activity>")
            xml("\(directory)/inforef.xml", "<inforef>\n</inforef>")
            xml("\(directory)/roles.xml", emptyRoles)
            xml("\(directory)/grades.xml", "<activity_gradebook>\n  <grade_items>\n  </grade_items>\n  <grade_letters>\n  </grade_letters>\n</activity_gradebook>")
            xml("\(directory)/grade_history.xml", emptyGradeHistory)
            xml("\(directory)/filters.xml", emptyFilters)
            xml("\(directory)/calendar.xml", "<events>\n</events>")
            xml("\(directory)/competencies.xml", "<course_module_competencies>\n  <competencies>\n  </competencies>\n</course_module_competencies>")
        }

        // Sans gradebook.xml, Moodle crée lui-même le carnet de notes du cours restauré.
        xml("files.xml", "<files>\n</files>")
        xml("groups.xml", "<groups>\n  <groupings>\n  </groupings>\n</groups>")
        xml("roles.xml", "<roles_definition>\n</roles_definition>")
        xml("scales.xml", "<scales_definition>\n</scales_definition>")
        xml("outcomes.xml", "<outcomes_definition>\n</outcomes_definition>")
        xml("questions.xml", "<question_categories>\n</question_categories>")
        xml("completion.xml", "<course_completion>\n</course_completion>")
        xml("badges.xml", "<badges>\n</badges>")
        xml("grade_history.xml", emptyGradeHistory)
        return StoredZip.archive(files)
    }
}
