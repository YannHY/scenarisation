<?php
declare(strict_types=1);
require_once __DIR__ . '/../lib/outcome-alignment.php';

function check_alignment(bool $ok, string $message): void {
    if (!$ok) throw new RuntimeException($message);
}

$meta = ['sliders' => [
    ['id' => 'o1', 'verb' => 'Expliquer', 'text' => 'la photosynthèse'],
    ['id' => 'o2', 'categoryLabel' => 'Appliquer', 'text' => 'un protocole'],
    ['id' => 'o3', 'verb' => '', 'text' => ''],
    ['id' => 'o4', 'verb' => 'Rédiger', 'text' => ''],
    'invalide',
]];
$sessions = [
    ['activities' => [
        ['title' => 'Vidéo', 'evaluationMode' => 'none', 'outcomeIds' => ['o1', 'o1', 'inconnu']],
        ['title' => 'Quiz', 'evaluationMode' => 'formative', 'outcomeIds' => ['o2', 'o1']],
    ]],
    ['activities' => [
        ['title' => 'Contrôle', 'evaluationMode' => 'summative', 'outcomeIds' => ['o1']],
        ['title' => 'Libre', 'evaluationMode' => 'diagnostic'],
    ]],
    'invalide',
];
$alignment = ld_outcome_alignment($meta, $sessions);
$outcomes = $alignment['outcomes'];
$numbers = fn(array $references): array => array_column($references, 'number');

check_alignment(count($outcomes) === 3, 'Empty and malformed outcomes are skipped');
check_alignment(array_column($outcomes, 'number') === [1, 2, 3], 'Outcomes are numbered from 1 in display order');
check_alignment($outcomes[0]['label'] === 'Expliquer · la photosynthèse', 'Verb and text form the label');
check_alignment($outcomes[1]['label'] === 'Appliquer · un protocole', 'The Bloom category stands in for a missing verb');
check_alignment($outcomes[2]['label'] === 'Rédiger', 'A lone verb is a valid label');
check_alignment($numbers($outcomes[0]['developing']) === ['1.1', '1.2'], 'Summative activities do not develop an outcome');
check_alignment($numbers($outcomes[0]['assessing']) === ['1.2', '2.1'], 'Formative and summative activities assess an outcome');
check_alignment($numbers($outcomes[1]['developing']) === ['1.2'] && $numbers($outcomes[1]['assessing']) === ['1.2'], 'A formative activity both develops and assesses');
check_alignment($outcomes[2]['developing'] === [] && $outcomes[2]['assessing'] === [], 'An untargeted outcome has no activity');
check_alignment($alignment['byActivity'] === ['0:0' => [1], '0:1' => [1, 2], '1:0' => [1]], 'Activities list their outcome numbers once, in order');
check_alignment($alignment['hasLinks'] === true, 'Links are detected');

$legacy = ld_outcome_alignment(['sliders' => "Comprendre le cycle\nde l’eau"], [['activities' => [['outcomeIds' => ['x']]]]]);
check_alignment(count($legacy['outcomes']) === 1 && $legacy['hasLinks'] === false, 'A legacy text outcome is kept as one unlinked outcome');
$malformed = ld_outcome_alignment(
    ['sliders' => [
        ['id' => 'dup', 'verb' => ['tableau'], 'text' => 'premier'],
        ['id' => 'dup', 'verb' => 'Second', 'text' => ['tableau']],
    ]],
    [['activities' => [['title' => ['tableau'], 'evaluationMode' => ['tableau'], 'outcomeIds' => ['dup', ['x']]]]]]
);
check_alignment(array_column($malformed['outcomes'], 'label') === ['premier', 'Second'], 'Non-scalar fields are read as empty text');
check_alignment(count($malformed['outcomes'][0]['developing']) === 1 && $malformed['outcomes'][1]['developing'] === [], 'A duplicated id links to the first outcome');
check_alignment($malformed['outcomes'][0]['developing'][0]['title'] === '', 'A malformed activity title is empty');

$empty = ld_outcome_alignment([], []);
check_alignment($empty === ['outcomes' => [], 'byActivity' => [], 'hasLinks' => false], 'A scenario without outcome is supported');

echo "16 outcome alignment checks passed\n";
