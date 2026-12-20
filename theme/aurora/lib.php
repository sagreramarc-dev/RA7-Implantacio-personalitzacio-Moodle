<?php
// This file is part of Moodle - http://moodle.org/
//
// Moodle is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// Moodle is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Moodle.  If not, see <http://www.gnu.org/licenses/>.

/**
 * Funcions del tema Aurora.
 *
 * @package    theme_aurora
 * @copyright  2026 Marc Sagrera
 * @license    http://www.gnu.org/copyleft/gpl.html GNU GPL v3 or later
 */

defined('MOODLE_INTERNAL') || die();

/**
 * SCSS principal: el preset per defecte de Boost seguit dels estils propis del tema.
 *
 * @param theme_config $theme
 * @return string
 */
function theme_aurora_get_main_scss_content($theme) {
    global $CFG;

    $scss = file_get_contents($CFG->dirroot . '/theme/boost/scss/preset/default.scss');
    $scss .= "\n" . file_get_contents(__DIR__ . '/scss/aurora.scss');
    return $scss;
}

/**
 * SCSS que va abans de tot: les variables amb els colors del centre.
 *
 * @param theme_config $theme
 * @return string
 */
function theme_aurora_get_pre_scss($theme) {
    return file_get_contents(__DIR__ . '/scss/pre.scss');
}

/**
 * SCSS extra: el que afegeix Boost (imatges de fons configurades a Boost).
 *
 * @param theme_config $theme
 * @return string
 */
function theme_aurora_get_extra_scss($theme) {
    global $CFG;
    require_once($CFG->dirroot . '/theme/boost/lib.php');
    return theme_boost_get_extra_scss($theme);
}

/**
 * CSS precompilat de Boost, que es fa servir mentre es compila el nostre.
 *
 * @return string
 */
function theme_aurora_get_precompiled_css() {
    global $CFG;
    return file_get_contents($CFG->dirroot . '/theme/boost/style/moodle.css');
}
