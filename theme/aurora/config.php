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
 * Tema Aurora: tema fill de Boost per a l'Institut Aurora Boreal.
 *
 * @package    theme_aurora
 * @copyright  2026 Marc Sagrera
 * @license    http://www.gnu.org/copyleft/gpl.html GNU GPL v3 or later
 */

defined('MOODLE_INTERNAL') || die();

$THEME->name = 'aurora';

// Hereta de Boost: les disposicions (layouts), plantilles i estils que no canviem són els de Boost.
$THEME->parents = ['boost'];

$THEME->sheets = [];
$THEME->editor_sheets = [];
$THEME->editor_scss = ['editor'];
$THEME->usefallback = true;

// SCSS: preset de Boost + els nostres estils (lib.php).
$THEME->scss = function($theme) {
    return theme_aurora_get_main_scss_content($theme);
};
$THEME->prescsscallback = 'theme_aurora_get_pre_scss';
$THEME->extrascsscallback = 'theme_aurora_get_extra_scss';
$THEME->precompiledcsscallback = 'theme_aurora_get_precompiled_css';

$THEME->yuicssmodules = [];
$THEME->rendererfactory = 'theme_overridden_renderer_factory';
$THEME->requiredblocks = '';
$THEME->addblockposition = BLOCK_ADDBLOCK_POSITION_FLATNAV;
$THEME->iconsystem = \core\output\icon_system::FONTAWESOME;
$THEME->haseditswitch = true;
$THEME->usescourseindex = true;
$THEME->activityheaderconfig = [
    'notitle' => true,
];
$THEME->enable_dock = false;
