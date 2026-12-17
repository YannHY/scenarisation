<?php
declare(strict_types=1);

/*
 * Alignement entre les acquis d’apprentissage d’un scénario et ses activités, pour les pages
 * rendues côté serveur. Reprend les règles de js/editor/verification.js : une activité « travaille »
 * un acquis sauf si elle l’évalue de façon sommative ou certificative, et l’« évalue » si son
 * évaluation est formative, sommative ou certificative.
 */

/** Texte d’un champ du document : une valeur qui n’est pas scalaire (tableau, objet) vaut une chaîne vide. */
function ld_outcome_text(mixed $value): string
{
    return is_scalar($value) ? trim((string)$value) : '';
}

/** Acquis du scénario, numérotés à partir de 1 et indexés par identifiant. */
function ld_scenario_outcomes(array $meta): array
{
    $raw = $meta['sliders'] ?? [];
    if (is_string($raw)) {
        $raw = trim($raw) === '' ? [] : [['id' => '', 'verb' => '', 'text' => $raw]];
    }
    if (!is_array($raw)) {
        return [];
    }
    $outcomes = [];
    foreach ($raw as $item) {
        if (!is_array($item)) {
            continue;
        }
        $verb = ld_outcome_text($item['verb'] ?? '');
        if ($verb === '') {
            $verb = ld_outcome_text($item['categoryLabel'] ?? '');
        }
        $text = ld_outcome_text($item['text'] ?? '');
        if ($verb === '' && $text === '') {
            continue;
        }
        $outcomes[] = [
            'id' => is_scalar($item['id'] ?? null) ? (string)$item['id'] : '',
            'number' => count($outcomes) + 1,
            'verb' => $verb,
            'text' => $text,
            'label' => $verb !== '' && $text !== '' ? $verb . ' · ' . $text : $verb . $text,
            'developing' => [],
            'assessing' => [],
        ];
    }
    return $outcomes;
}

/**
 * Renvoie les acquis avec les activités qui les travaillent et les évaluent, les numéros d’acquis
 * visés par activité (clé « moment:activité », à partir de 0) et la présence d’au moins un lien.
 */
function ld_outcome_alignment(array $meta, array $sessions): array
{
    $outcomes = ld_scenario_outcomes($meta);
    $indexById = [];
    foreach ($outcomes as $index => $outcome) {
        // Si deux acquis partagent un identifiant, le premier reçoit les liens, comme dans l’éditeur.
        if ($outcome['id'] !== '' && !isset($indexById[$outcome['id']])) {
            $indexById[$outcome['id']] = $index;
        }
    }
    $byActivity = [];
    foreach (array_values($sessions) as $sessionIndex => $session) {
        $activities = is_array($session) && is_array($session['activities'] ?? null) ? $session['activities'] : [];
        foreach (array_values($activities) as $activityIndex => $activity) {
            $ids = is_array($activity) && is_array($activity['outcomeIds'] ?? null) ? $activity['outcomeIds'] : [];
            $numbers = [];
            $mode = is_array($activity) ? ld_outcome_text($activity['evaluationMode'] ?? 'none') : 'none';
            $reference = [
                'number' => ($sessionIndex + 1) . '.' . ($activityIndex + 1),
                'title' => is_array($activity) ? ld_outcome_text($activity['title'] ?? '') : '',
            ];
            foreach ($ids as $id) {
                $index = is_scalar($id) ? ($indexById[(string)$id] ?? null) : null;
                if ($index === null || in_array($outcomes[$index]['number'], $numbers, true)) {
                    continue;
                }
                $numbers[] = $outcomes[$index]['number'];
                if (!in_array($mode, ['summative', 'certificative'], true)) {
                    $outcomes[$index]['developing'][] = $reference;
                }
                if (in_array($mode, ['formative', 'summative', 'certificative'], true)) {
                    $outcomes[$index]['assessing'][] = $reference;
                }
            }
            if ($numbers) {
                sort($numbers);
                $byActivity[$sessionIndex . ':' . $activityIndex] = $numbers;
            }
        }
    }
    return ['outcomes' => $outcomes, 'byActivity' => $byActivity, 'hasLinks' => $byActivity !== []];
}
