import Foundation

// Calques du document Icon Composer assets/AppIcon.icon : un disque partagé en six secteurs, aux proportions
// et dans l’ordre des six types d’apprentissage, du haut et dans le sens horaire.
// Tous les secteurs ont le même centre et le même rayon ; deux secteurs voisins sont séparés par un joint
// de largeur constante, obtenu en décalant chaque bord radial d’un demi-joint vers l’intérieur du secteur.
// Les couleurs et le verre sont réglés dans icon.json : les calques ne portent que des formes noires.
// Usage : swift packaging/CreateIconLayers.swift (depuis le dossier app/).
let assets = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../assets/AppIcon.icon/Assets").standardizedFileURL
let segments: [(name: String, degrees: Double)] = [
    ("1-teal", 100), ("2-coral", 30), ("3-violet", 70), ("4-vert", 35), ("5-bleu", 75), ("6-ambre", 50),
]
precondition(segments.reduce(0) { $0 + $1.degrees } == 360)
let canvas = 1024.0, center = canvas / 2, radius = 440.0, halfJoint = 10.0

/// Point à la distance `distance` du centre, dans la direction `degrees` (0 en haut, sens horaire).
func point(_ degrees: Double, _ distance: Double) -> (Double, Double) {
    let angle = degrees * .pi / 180
    return (center + distance * sin(angle), center - distance * cos(angle))
}
func format(_ value: Double) -> String { String(format: "%.3f", value) }

var start = 0.0
for segment in segments {
    let end = start + segment.degrees
    let half = segment.degrees / 2 * .pi / 180
    // Sommet intérieur : intersection des deux bords décalés, sur la bissectrice.
    let apex = point(start + segment.degrees / 2, halfJoint / sin(half))
    // Extrémités de l’arc : points du cercle situés à un demi-joint de chaque bord radial.
    let inset = asin(halfJoint / radius) * 180 / .pi
    let first = point(start + inset, radius), last = point(end - inset, radius)
    let large = segment.degrees - 2 * inset > 180 ? 1 : 0
    let path = "M\(format(apex.0)) \(format(apex.1)) L\(format(first.0)) \(format(first.1)) "
        + "A\(format(radius)) \(format(radius)) 0 \(large) 1 \(format(last.0)) \(format(last.1)) Z"
    let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\
    <path d="\(path)" fill="#000000"/></svg>

    """
    try svg.write(to: assets.appendingPathComponent("\(segment.name).svg"), atomically: true, encoding: .utf8)
    start = end
}
