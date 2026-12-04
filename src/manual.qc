/*
	manual.qc

	Original author unsure, but probably Robert 'Frog' Field.
	Restored by decompiling waypoint progs.dat, and improved by DrLex 2024-2026.
	The FrogBot source was given a GPL license by Robert Field in 2007.
	And even if you think that message was fake, this is all so old
	that copyright doesn't mean much anymore anyhow.
*/

#include "settings.h"

#ifdef MANUAL

void() ConnectMarker;
void() DisconnectMarker;
void() ClearPathModes;
void() SaveCoords;
void() SavePaths;
void() DumpMarkerInfo;
float(entity marker) changed_view_ofs_z;
void() ZoneInfo;
void() MoveToActiveMarker;

void() AdjustTravelPenalties;

/*
============
Select/Deselect

Selected: Quake guy with axe
Deselected: Quake guy with shotgun
============
*/
void(entity marker) Select = { marker.display.frame = 0; }
void(entity marker) Deselect = { if (marker) marker.display.frame = 12; }

/*
============
CheckReachable

Unsure what this is for. It is not related to T_UNREACHABLE marker mode.
My best guess is to check whether the bot could get stuck on something
in between 2 markers?
============
*/
void(entity marker) CheckReachable =
{
	rel_pos = ((marker.absmin + marker.view_ofs) -
	           (active_marker.absmin + active_marker.view_ofs));
	rel_pos_z = 0;
	yaw = vectoyaw(rel_pos);
	dist = vlen(rel_pos);
	test_enemy = self;
	self = spawn();
	self.classname = "fb_disposable";
	self.model = "/";
	self.frame = 31;
	self.modelindex = modelindex_player;
	setsize(self, VEC_HULL_MIN, VEC_HULL_MAX);
	setorigin(self, (active_marker.absmin + active_marker.view_ofs));
	self.flags = FL_ONGROUND_PARTIALGROUND;
	self.movetype = MOVETYPE_STEP;
	self.solid = SOLID_SLIDEBOX;
	test_count = floor(dist * 0.03125);
	bprint(ftos(test_count), "\n");
	if (test_count > 7)
	{
		bprint("Reachable TOO FAR\n");
		self.movetype = 0;
		self.solid = 0;
		self = test_enemy;
		return;
	}
	while (test_count)
	{
		if (!walkmove(yaw, 32))
		{
			bprint("Reachable FAIL\n");
			self.movetype = 0;
			self.solid = 0;
			self = test_enemy;
			return;
		}
		test_count = test_count - 1;
	}
	bprint("Reachable SUCCESS\n");
	self.movetype = 0;
	self.solid = 0;
	self = test_enemy;
};


/*
============
Helper routines for printing path mode assignments
============
*/
void(string print_string, float path_number) PrintDescription =
{
	bprint("marker ", print_string, " on path ", ftos(path_number), "\n");
};

void(float descr, string print_string) DescriptionMarker =
{
	if (path_mode & descr)
	{
		if (from_marker.P0 == to_marker)
		{
			PrintDescription(print_string, 0);
			from_marker.D0 = (from_marker.D0 | descr);
		}
		else if (from_marker.P1 == to_marker)
		{
			PrintDescription(print_string, 1);
			from_marker.D1 = (from_marker.D1 | descr);
		}
		else if (from_marker.P2 == to_marker)
		{
			PrintDescription(print_string, 2);
			from_marker.D2 = (from_marker.D2 | descr);
		}
		else if (from_marker.P3 == to_marker)
		{
			PrintDescription(print_string, 3);
			from_marker.D3 = (from_marker.D3 | descr);
		}
		else if (from_marker.P4 == to_marker)
		{
			PrintDescription(print_string, 4);
			from_marker.D4 = (from_marker.D4 | descr);
		}
		else if (from_marker.P5 == to_marker)
		{
			PrintDescription(print_string, 5);
			from_marker.D5 = (from_marker.D5 | descr);
		}
		else if (from_marker.P6 == to_marker)
		{
			PrintDescription(print_string, 6);
			from_marker.D6 = (from_marker.D6 | descr);
		}
		else if (from_marker.P7 == to_marker)
		{
			PrintDescription(print_string, 7);
			from_marker.D7 = (from_marker.D7 | descr);
		}
	}
};


/*
============
manual_marker_touch

Actions to perform when 'touching' a marker in manual mode.
============
*/
void(entity marker) manual_marker_touch =
{
	// Untouchable markers can only be selected in CMM
	if (marker.T & T_NOTOUCH)
	if (! (mode & CLOSEST_MARKER))
		return;

	if (mode & STATIC_ACTIVE_MARKER)
	{
		if (!active_marker)
			return;
		if (marker == active_marker)
			return;
		if (mode & CONNECT_MARKERS)
		{
			from_marker = active_marker;
			to_marker = marker;
			if (path_mode == DISCONNECT_MARKERS)
				DisconnectMarker();
			else if (path_mode == CLEAR_PATH_MODES)
				ClearPathModes();
			else if (path_mode == LINKED_DOOR && to_marker.classname != "door")
				bprint("Error: target marker must be a door");
			else
			{
				ConnectMarker();
				if (mode & ONE_WAY)
				{
					DescriptionMarker(JUMP_LEDGE, "jump ledge");
					DescriptionMarker(ROCKET_JUMP, "rocket jump");
					DescriptionMarker(PRECISE_JUMP, "precise jump");
					DescriptionMarker(SLOW_DOWN, "slow down");
					DescriptionMarker(JUST_GO, "just GO");
					DescriptionMarker(NARROW_PATH, "narrow");
					DescriptionMarker(FOCUS_PATH, "focused");
					DescriptionMarker(WALL_STRAFE, "wall strafe jump");
					DescriptionMarker(NEED_SHOOT, "need shoot");
					DescriptionMarker(SHOOT_AT, "shoot at trigger");
					DescriptionMarker(LINKED_DOOR, "linked door");
				}
				else
				{
					from_marker = marker;
					to_marker = active_marker;
					ConnectMarker();
				}
			}
			mode = mode - CONNECT_MARKERS;
		}
		if (mode & DISPLAY_TRAVEL_TIME)
		{
			path_normal = TRUE;
			from_marker = active_marker;
			if(marker.zone_marker)
			{
				marker.zone_marker();
				marker.sub_arrival_time();
				AdjustTravelPenalties();
				bprint("time from active marker = ", ftos(traveltime), "\n");
			}
			else bprint("paths not yet calculated\n");
			from_marker = marker;
			if(active_marker.zone_marker)
			{
				active_marker.zone_marker();
				active_marker.sub_arrival_time();
				AdjustTravelPenalties();
				bprint("time to active marker = ", ftos(traveltime), "\n");
			}
			else bprint("paths not yet calculated\n");
			mode = mode - DISPLAY_TRAVEL_TIME;
		}
		if (mode & DISPLAY_REACHABLE)
		{
			test_enemy = first_client;
			while (test_enemy)
			{
				test_enemy.oldsolid = test_enemy.solid;
				test_enemy.solid = SOLID_NOT;
				test_enemy = test_enemy.next;
			}
			CheckReachable(marker);
			test_enemy = first_client;
			while (test_enemy)
			{
				test_enemy.solid = test_enemy.oldsolid;
				test_enemy = test_enemy.next;
			}
			mode = mode - DISPLAY_REACHABLE;
		}
	}
	else
	{
		Deselect(active_marker);
		active_marker = marker;
		Select(active_marker);
	}
};

/*
============
UpdateBioHzd

Use similar logic as in Calc_G_time_1 to set T_BIOHZD
flag on new/moved markers depending on slime presence
============
*/
void(entity mk) UpdateBioHzd =
{
	m_pos = mk.absmin + mk.view_ofs;
	content = pointcontents(m_pos + '0 0 4');
	if (content == CONTENT_SLIME)
		mk.T = mk.T | T_BIOHZD;
	else
		mk.T = mk.T - (mk.T & T_BIOHZD);
};

void() SpawnNewMarker =
{
	spawn_marker((self.origin - '0 0 22') + self.view_ofs);
	marker_index = marker_index + 1;
	marker_.index = marker_index;
	UpdateBioHzd(marker_);
};

void() RemoveActiveMarker =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	if (active_marker.classname != "marker")
	{
		bprint("Active marker cannot be removed\n");
		return;
	}

	m = last_marker;
	while (m)
	{
		if (m.index > active_marker.index)
			m.index = m.index - 1;
		if (m.P0 == active_marker)
			m.P0 = world;
		if (m.P1 == active_marker)
			m.P1 = world;
		if (m.P2 == active_marker)
			m.P2 = world;
		if (m.P3 == active_marker)
			m.P3 = world;
		if (m.P4 == active_marker)
			m.P4 = world;
		if (m.P5 == active_marker)
			m.P5 = world;
		if (m.P6 == active_marker)
			m.P6 = world;
		if (m.P7 == active_marker)
			m.P7 = world;
		m = m.marker_linkrev;
	}
	RemoveMarker(active_marker);
	remove(active_marker);
	bprint("active marker removed\n");
	active_marker = world;
	self.touch_marker = world;
	marker_index = marker_index - 1;
};

void() CleanUpTemporaries =
{
	marker_ = world;
	marker_ = find(marker_, classname, "fb_disposable");
	while (marker_)
	{
		remove(marker_);
		marker_ = find(marker_, classname, "fb_disposable");
	}
};

void() DisableActiveMarker =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	CleanUpTemporaries();
	bprint("active marker disabled\n");
	Deselect(active_marker);
	active_marker = world;
	if (!(mode & STATIC_ACTIVE_MARKER))
	{
		mode = (mode | STATIC_ACTIVE_MARKER);
		bprint("static active marker ON\n");
	}
};

/*
============
ClearActiveMarker

Wipe paths and their descriptions, only outgoing if one-way mode,
otherwise both outgoing and incoming.
============
*/
void() ClearActiveMarker =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	active_marker.P7 = world;
	active_marker.P6 = world;
	active_marker.P5 = world;
	active_marker.P4 = world;
	active_marker.P3 = world;
	active_marker.P2 = world;
	active_marker.P1 = world;
	active_marker.P0 = world;
	active_marker.D7 = 0;
	active_marker.D6 = 0;
	active_marker.D5 = 0;
	active_marker.D4 = 0;
	active_marker.D3 = 0;
	active_marker.D2 = 0;
	active_marker.D1 = 0;
	active_marker.D0 = 0;
	bprint("Active marker outgoing paths cleared\n");
	if (mode & ONE_WAY)
		return;

	marker_ = last_marker;
	local float cleared = 0;
	while (marker_)
	{
		if (marker_.P0 == active_marker)
		{
			marker_.P0 = world;
			marker_.D0 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P1 == active_marker)
		{
			marker_.P1 = world;
			marker_.D1 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P2 == active_marker)
		{
			marker_.P2 = world;
			marker_.D2 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P3 == active_marker)
		{
			marker_.P3 = world;
			marker_.D3 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P4 == active_marker)
		{
			marker_.P4 = world;
			marker_.D4 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P5 == active_marker)
		{
			marker_.P5 = world;
			marker_.D5 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P6 == active_marker)
		{
			marker_.P6 = world;
			marker_.D6 = 0;
			cleared = cleared + 1;
		}
		else if (marker_.P7 == active_marker)
		{
			marker_.P7 = world;
			marker_.D7 = 0;
			cleared = cleared + 1;
		}
		marker_ = marker_.marker_linkrev;
	}
	if (cleared)
		bprint("Active marker ", ftos(cleared), " incoming paths cleared\n");
	else
		bprint("No incoming paths to be cleared\n");
};

/*
============
ToggleWaypointRJ

Bot will always want to RJ in waypoint tool, allow toggle
============
*/
void() ToggleWaypointRJ =
{
	if (no_rocketjump)
		{ no_rocketjump = FALSE; bprint("RJ enabled\n"); }
	else
		{ no_rocketjump = TRUE; bprint("RJ disabled\n"); }
};

/*
============
SetDoorDOpen

Set d_door_open property on a door marker depending on its current position.
============
*/
void() SetDoorDOpen =
{
	if (active_marker.classname != "door")
	{
		bprint("Error: no door marker is selected\n");
		return;
	}
	if (active_marker.origin == active_marker.oldorigin)
	{
		bprint("Error: door is closed\n");
		return;
	}
	active_marker.d_door_open = rint(vlen(active_marker.origin - active_marker.pos2));
	if (active_marker.d_door_open)
		bprint("d_door_open for m", ftos(active_marker.index), " set to ", ftos(active_marker.d_door_open), "\n");
	else
	{
		active_marker.d_door_open = 10;
		bprint("d_door_open for m", ftos(active_marker.index), " set to default (10)\n");
	}
};

/*
===========
SetGoalOverride

Force bot to go through specific sequence of up to 2 markers
============
*/
void() SetGoalOverride =
{
	local float clear = FALSE;
	if (! active_marker) clear = TRUE;
	else if(active_marker == goal_override2) clear = TRUE;
	else if(! goal_override2 && active_marker == goal_override1) clear = TRUE;
	if (clear)
	{
		goal_override1 = goal_override2 = world;
		bprint("Goal overrides cleared\n");
		return;
	}

	if (goal_override2)
	{
		goal_override1 = goal_override2;
		goal_override2 = active_marker;
		bprint("Goal overrides shifted: first m", ftos(goal_override1.index), ", then m", ftos(goal_override2.index), "\n");
	}
	else if (goal_override1)
	{
		goal_override2 = active_marker;
		bprint("Goal override added: first m", ftos(goal_override1.index), ", then m", ftos(goal_override2.index), "\n");
	}
	else
	{
		goal_override1 = active_marker;
		bprint("Goal override set: m", ftos(goal_override1.index), "\n");
	}
};

/*
============
ClosestMarker

Similar to LocateMarker in marker_util, but tweaked for manual mode
and with detection of 4 nearest (or overlapping) markers
============
*/
entity(vector org) ClosestMarker =
{
	local vector view_org = org + '0 0 22';
	local vector trace_org = org + '0 0 16';
	local float shortest_distance = 1000000;
	local float next_dist1 = 1000000;
	local float next_dist2 = 1000000;
	local float next_dist3 = 1000000;
	closest_marker = world;
	local entity next_closest1 = world;
	local entity next_closest2 = world;
	local entity next_closest3 = world;

	marker_ = findradius(view_org, 1000);
	while (marker_)
	{
		if (marker_.fl_marker)
		{
			marker_pos = marker_.absmin + marker_.view_ofs;
			distance = vlen(marker_pos - view_org);
			// Penalize markers behind geometry, but not if very near
			if (distance > 48)
			{
				traceline(trace_org, marker_pos, TRUE, dropper);
				if (trace_fraction != 1)
					distance = distance + 1000;
			}
			if (distance < shortest_distance)
			{
				next_dist3 = next_dist2;
				next_closest3 = next_closest2;
				next_dist2 = next_dist1;
				next_closest2 = next_closest1;
				next_dist1 = shortest_distance;
				next_closest1 = closest_marker;
				shortest_distance = distance;
				closest_marker = marker_;
			}
			else if (distance < next_dist1)
			{
				next_dist3 = next_dist2;
				next_closest3 = next_closest2;
				next_dist2 = next_dist1;
				next_closest2 = next_closest1;
				next_dist1 = distance;
				next_closest1 = marker_;
			}
			else if (distance < next_dist2)
			{
				next_dist3 = next_dist2;
				next_closest3 = next_closest2;
				next_dist2 = distance;
				next_closest2 = marker_;
			}
			else if (distance < next_dist3)
			{
				next_dist3 = distance;
				next_closest3 = marker_;
			}
		}
		marker_ = marker_.chain;
	}

	if (alt_marker_idx == 0 || next_closest1 == world)
		return closest_marker;
	if (alt_marker_idx == 1 || next_closest2 == world)
		return next_closest1;
	if (alt_marker_idx == 2 || next_closest3 == world)
		return next_closest2;
	return next_closest3;
};

/*
============
SpinMarkerDisplay

Causes marker to spin around its axis
============
*/
void(entity marker) SpinMarkerDisplay =
{
	marker.display.angles_y = (marker.display.angles_y + (frametime * 90));
};

/*
============
DisplayZone

Show all markers of same zone as the selected marker
============
*/
void() DisplayZone =
{
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.Z_ == active_marker.Z_)
			SpinMarkerDisplay(marker_);
		marker_ = marker_.marker_linkrev;
	}
};

/*
============
DisplayType

Show all markers of the currently selected type
============
*/
void() DisplayType =
{
	if (! type_mode)
		return;
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.T & SAVED_T)
		if ((marker_.T & type_mode) == type_mode)
			SpinMarkerDisplay(marker_);
		marker_ = marker_.marker_linkrev;
	}
};

/*
============
DisplayBioHzd

Show all markers that are considered to require a biosuit or pentagram
============
*/
void() DisplayBioHzd =
{
	local float bio_bits = (T_BIOHZD | T_FORCESLIME);
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.T & bio_bits)
			SpinMarkerDisplay(marker_);
		marker_ = marker_.marker_linkrev;
	}
};

/*
============
Display

Whether to display this marker in path mode or not
============
*/
float(entity marker_P, float marker_D) Display =
{
	if (!marker_P)
		return FALSE;
	if (path_mode == DISCONNECT_MARKERS)
		return TRUE;
	return ((path_mode & marker_D) == path_mode);
};

/*
============
MarkerDisplay

Update marker display in current frame
============
*/
void() MarkerDisplay =
{
	origin_ = self.origin;
	if (mode & CLOSEST_MARKER) {
		// override touch_marker
		closest_marker = ClosestMarker(origin_);
		if (closest_marker) {
			self.touch_marker = closest_marker;
		}
	}
	if (self.touch_marker)
		manual_marker_touch(self.touch_marker);

	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.classname == "marker")
			display_origin = marker_.origin;
		else
		{
			display_origin = marker_.absmin + marker_.view_ofs;
			setorigin(marker_.display, display_origin);
		}
		if (marker_.display)
		{
			if (vlen(display_origin - origin_) <= 750)
				marker_.display.model = "/";
			else
			{
				marker_.display.model = "";
			}
		}
		marker_ = marker_.marker_linkrev;
	}
	if ((mode & CLOSEST_MARKER) && ! (mode & STATIC_ACTIVE_MARKER))
	{
		Deselect(active_marker);
		active_marker = closest_marker;
	}
	if (!active_marker)
		return;
	Select(active_marker);
	if (mode & DISPLAY_ZONE)
	{
		DisplayZone();
		return;
	}

	if (mode & DISPLAY_TYPE)
	{
		DisplayType();
		return;
	}

	if (mode & DISPLAY_BIOHZD)
	{
		DisplayBioHzd();
		return;
	}

	if (mode & DISPLAY_RUNAWAY)
	{
		if (active_marker.RA0)
		if (!active_marker.RA0_type)
			SpinMarkerDisplay(active_marker.RA0);
		if (active_marker.RA1)
		if (!active_marker.RA1_type)
			SpinMarkerDisplay(active_marker.RA1);
		if (active_marker.RA2)
		if (!active_marker.RA2_type)
			SpinMarkerDisplay(active_marker.RA2);
		if (active_marker.RA3)
		if (!active_marker.RA3_type)
			SpinMarkerDisplay(active_marker.RA3);
		if (active_marker.RA4)
		if (!active_marker.RA4_type)
			SpinMarkerDisplay(active_marker.RA4);
		if (active_marker.RA5)
		if (!active_marker.RA5_type)
			SpinMarkerDisplay(active_marker.RA5);
		if (active_marker.RA6)
		if (!active_marker.RA6_type)
			SpinMarkerDisplay(active_marker.RA6);
		if (active_marker.RA7)
		if (!active_marker.RA7_type)
			SpinMarkerDisplay(active_marker.RA7);
	}
	else  // default: show connected markers of current path type
	{
		if (Display(active_marker.P0, active_marker.D0))
			SpinMarkerDisplay(active_marker.P0);
		if (Display(active_marker.P1, active_marker.D1))
			SpinMarkerDisplay(active_marker.P1);
		if (Display(active_marker.P2, active_marker.D2))
			SpinMarkerDisplay(active_marker.P2);
		if (Display(active_marker.P3, active_marker.D3))
			SpinMarkerDisplay(active_marker.P3);
		if (Display(active_marker.P4, active_marker.D4))
			SpinMarkerDisplay(active_marker.P4);
		if (Display(active_marker.P5, active_marker.D5))
			SpinMarkerDisplay(active_marker.P5);
		if (Display(active_marker.P6, active_marker.D6))
			SpinMarkerDisplay(active_marker.P6);
		if (Display(active_marker.P7, active_marker.D7))
			SpinMarkerDisplay(active_marker.P7);
	}
};

void() ConnectMarker =
{
	if (from_marker.P0 == to_marker)
		return;
	if (from_marker.P1 == to_marker)
		return;
	if (from_marker.P2 == to_marker)
		return;
	if (from_marker.P3 == to_marker)
		return;
	if (from_marker.P4 == to_marker)
		return;
	if (from_marker.P5 == to_marker)
		return;
	if (from_marker.P6 == to_marker)
		return;
	if (from_marker.P7 == to_marker)
		return;

	if (!from_marker.P0)
	{
		bprint("marker connected on path 0\n");
		from_marker.P0 = to_marker;
		from_marker.D0 = 0;
	}
	else if (!from_marker.P1)
	{
		bprint("marker connected on path 1\n");
		from_marker.P1 = to_marker;
		from_marker.D1 = 0;
	}
	else if (!from_marker.P2)
	{
		bprint("marker connected on path 2\n");
		from_marker.P2 = to_marker;
		from_marker.D2 = 0;
	}
	else if (!from_marker.P3)
	{
		bprint("marker connected on path 3\n");
		from_marker.P3 = to_marker;
		from_marker.D3 = 0;
	}
	else if (!from_marker.P4)
	{
		bprint("marker connected on path 4\n");
		from_marker.P4 = to_marker;
		from_marker.D4 = 0;
	}
	else if (!from_marker.P5)
	{
		bprint("marker connected on path 5\n");
		from_marker.P5 = to_marker;
		from_marker.D5 = 0;
	}
	else if (!from_marker.P6)
	{
		bprint("marker connected on path 6\n");
		from_marker.P6 = to_marker;
		from_marker.D6 = 0;
	}
	else if (!from_marker.P7)
	{
		bprint("marker connected on path 7\n");
		from_marker.P7 = to_marker;
		from_marker.D7 = 0;
	}
	else
	{
		bprint("to_markers full.\n");
	}
};

void() DisconnectMarker =
{
	if (from_marker.P0 == to_marker)
	{
		bprint("marker disconnected on path 0\n");
		from_marker.P0 = world;
		from_marker.D0 = 0;
	}
	else if (from_marker.P1 == to_marker)
	{
		bprint("marker disconnected on path 1\n");
		from_marker.P1 = world;
		from_marker.D1 = 0;
	}
	else if (from_marker.P2 == to_marker)
	{
		bprint("marker disconnected on path 2\n");
		from_marker.P2 = world;
		from_marker.D2 = 0;
	}
	else if (from_marker.P3 == to_marker)
	{
		bprint("marker disconnected on path 3\n");
		from_marker.P3 = world;
		from_marker.D3 = 0;
	}
	else if (from_marker.P4 == to_marker)
	{
		bprint("marker disconnected on path 4\n");
		from_marker.P4 = world;
		from_marker.D4 = 0;
	}
	else if (from_marker.P5 == to_marker)
	{
		bprint("marker disconnected on path 5\n");
		from_marker.P5 = world;
		from_marker.D5 = 0;
	}
	else if (from_marker.P6 == to_marker)
	{
		bprint("marker disconnected on path 6\n");
		from_marker.P6 = world;
		from_marker.D6 = 0;
	}
	else if (from_marker.P7 == to_marker)
	{
		bprint("marker disconnected on path 7\n");
		from_marker.P7 = world;
		from_marker.D7 = 0;
	}
	else
		bprint("marker was not connected\n");

	if(mode & ONE_WAY)
		return;
	if (to_marker.P0 == from_marker)
	{
		bprint("reverse path 0 disconnected\n");
		to_marker.P0 = world;
		to_marker.D0 = 0;
	}
	else if (to_marker.P1 == from_marker)
	{
		bprint("reverse path 1 disconnected\n");
		to_marker.P1 = world;
		to_marker.D1 = 0;
	}
	else if (to_marker.P2 == from_marker)
	{
		bprint("reverse path 2 disconnected\n");
		to_marker.P2 = world;
		to_marker.D2 = 0;
	}
	else if (to_marker.P3 == from_marker)
	{
		bprint("reverse path 3 disconnected\n");
		to_marker.P3 = world;
		to_marker.D3 = 0;
	}
	else if (to_marker.P4 == from_marker)
	{
		bprint("reverse path 4 disconnected\n");
		to_marker.P4 = world;
		to_marker.D4 = 0;
	}
	else if (to_marker.P5 == from_marker)
	{
		bprint("reverse path 5 disconnected\n");
		to_marker.P5 = world;
		to_marker.D5 = 0;
	}
	else if (to_marker.P6 == from_marker)
	{
		bprint("reverse path 6 disconnected\n");
		to_marker.P6 = world;
		to_marker.D6 = 0;
	}
	else if (to_marker.P7 == from_marker)
	{
		bprint("reverse path 7 disconnected\n");
		to_marker.P7 = world;
		to_marker.D7 = 0;
	}
};

void() ClearPathModes =
{
	if ((from_marker.D0 & SAVED_DESCRIPTION) && (from_marker.P0 == to_marker))
	{
		bprint("path mode cleared on path 0\n");
		from_marker.D0 = from_marker.D0 - (from_marker.D0 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D1 & SAVED_DESCRIPTION) && from_marker.P1 == to_marker)
	{
		bprint("path mode cleared on path 1\n");
		from_marker.D1 = from_marker.D1 - (from_marker.D1 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D2 & SAVED_DESCRIPTION) && from_marker.P2 == to_marker)
	{
		bprint("path mode cleared on path 2\n");
		from_marker.D2 = from_marker.D2 - (from_marker.D2 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D3 & SAVED_DESCRIPTION) && from_marker.P3 == to_marker)
	{
		bprint("path mode cleared on path 3\n");
		from_marker.D3 = from_marker.D3 - (from_marker.D3 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D4 & SAVED_DESCRIPTION) && from_marker.P4 == to_marker)
	{
		bprint("path mode cleared on path 4\n");
		from_marker.D4 = from_marker.D4 - (from_marker.D4 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D5 & SAVED_DESCRIPTION) && from_marker.P5 == to_marker)
	{
		bprint("path mode cleared on path 5\n");
		from_marker.D5 = from_marker.D5 - (from_marker.D5 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D6 & SAVED_DESCRIPTION) && from_marker.P6 == to_marker)
	{
		bprint("path mode cleared on path 6\n");
		from_marker.D6 = from_marker.D6 - (from_marker.D6 & SAVED_DESCRIPTION);
	}
	else if ((from_marker.D7 & SAVED_DESCRIPTION) && from_marker.P7 == to_marker)
	{
		bprint("path mode cleared on path 7\n");
		from_marker.D7 = from_marker.D7 - (from_marker.D7 & SAVED_DESCRIPTION);
	}
	else
		bprint("no path modes to be cleared\n");
};

/*
============
TeleportAutoConnect

Connects a trigger_teleport to its destination marker,
after removing any extraneous outgoing paths.
============
*/
void() TeleportAutoConnect =
{
	if (!active_marker)
		return;
	if (active_marker.classname == "info_teleport_destination")
	{
		local entity marker_orig = active_marker;
		marker_ = find(world, target, marker_orig.targetname);
		if (!marker_)
		{
			bprint("no trigger_teleport has this marker as its destination!\n");
			return;
		}
		Deselect(active_marker);
		active_marker = marker_;
		bprint("trigger_teleport m", ftos(marker_.index), " leads to destination m", ftos(marker_orig.index), "\n");
		MoveToActiveMarker();
		marker_ = find(marker_, target, marker_orig.targetname);
		while (marker_ != world)
		{
			bprint("  m", ftos(marker_.index), " also leads to destination m", ftos(marker_orig.index), "\n");
			marker_ = find(marker_, target, marker_orig.targetname);
		}
		return;
	}
	if (active_marker.classname != "trigger_teleport")
	{
		bprint("active marker is not a trigger_teleport or destination\n");
		return;
	}
	if (!active_marker.enemy)
	{
		bprint("teleport trigger m", active_marker.index, " has no destination\n");
		return;
	}

	local float save_mode = mode;
	mode = mode | ONE_WAY;
	ClearActiveMarker();
	mode = save_mode;
	active_marker.P0 = active_marker.enemy;
	bprint("trigger_teleport m", ftos(active_marker.index), " connected to destination m", ftos(active_marker.enemy.index), "\n");
};


/*
============
Waypoint saving routines begin here
============
*/
void() SaveMarkers =
{
	if (paths_computed || map_lacks_waypoints)
	{
		save_state = 0;
		bprint("\nvoid() map_", mapname, " =\n{\n");
		bprint("custom_marker_start=", ftos(1 + item_marker_index), ";\n");
		m = first_extra_marker;
		save_position = spawn();
		save_position.nextthink = 0.001;
		save_position.think = SaveCoords;
	}
};

void() SaveCoords =
{
	self.nextthink = 0.001;
	count_ = 0;
	while (m)
	{
		bprint("N(", ftos(m.origin_x), ",", ftos(m.origin_y), ",", ftos(m.origin_z), ");");
		count_ = count_ + 1;
		m = m.marker_linkfwd;
		if (count_ >= 4)
		{
			bprint("\n");
			return;
		}
	}
	if (count_)
		bprint("\n");
	bprint("LSQ();\n");
	m = first_marker;
	self.think = SavePaths;
};

void(string field) Save_m_P =
{
	if (m_P)
	{
		bprint("m", ftos(m.index), ".", field, "=m", ftos(m_P.index), ";");
		count_ = count_ + 1;
		pcount = pcount + 1;
		if (pcount >= 6)
		{
			bprint("\n");
			pcount = 0;
		}
	}
};

void(string field) Save_m_D =
{
	if (m_P && (m_D & SAVED_DESCRIPTION))
	{
		bprint("m", ftos(m.index), ".", field, "=", ftos(m_D & SAVED_DESCRIPTION), ";");
		count_ = count_ + 1;
		pcount = pcount + 1;
		if (pcount >= 6)
		{
			bprint("\n");
			pcount = 0;
		}
	}
};

void(float rVal, string field) Save_m_R =
{
	if (rVal)
	{
		bprint("m", ftos(m.index), ".", field, "=", ftos(rVal), ";");
		count_ = count_ + 1;
		pcount = pcount + 1;
		if (pcount >= 6)
		{
			bprint("\n");
			pcount = 0;
		}
	}
};

void() SaveGlobals =
{
	if (desire_adj_G1 != 1)
	{
		bprint("desire_adj_G1=", ftos(desire_adj_G1), ";\n");
		count_ = 10;
	}
	if (desire_adj_G2 != 1)
	{
		bprint("desire_adj_G2=", ftos(desire_adj_G2), ";\n");
		count_ = 10;
	}
	if (force_raspawn)
	{
		bprint("force_raspawn=", ftos(force_raspawn), ";\n");
		count_ = 10;
	}
	if (interm_origin || interm_mangle)
	{
		bprint("AddIntermission(",
			ftos(interm_origin_x), ",",
			ftos(interm_origin_y), ",",
			ftos(interm_origin_z), ",");
		bprint(ftos(interm_mangle_x), ",",
			ftos(interm_mangle_y), ",",
			ftos(interm_mangle_z), ");\n");
		count_ = 10;
	}
};

void() SavePaths =
{
	self.nextthink = 0.001;
	count_ = 0;
	while (m)
	{
		if (save_state == 0)
		{
			if (m.Z_)
			{
				bprint("Z", ftos(m.Z_), "(m", ftos(m.index), ");");
				count_ = count_ + 1;
			}
		}
		else if (save_state == 1)
		{
			// Do not save default goal values for items
			if (m.G_)
			if ((m.classname != "item_cells") || (m.G_ != 19))
			if ((m.classname != "weapon_supernailgun") || (m.G_ != 20))
			if ((m.classname != "weapon_supershotgun") || (m.G_ != 21))
			if ((m.classname != "weapon_nailgun") || (m.G_ != 22))
			if ((m.classname != "item_spikes") || (m.G_ != 23))
			if ((m.classname != "item_shells") || (m.G_ != 24))
			{
				bprint("G", ftos(m.G_), "(m", ftos(m.index), ");");
				count_ = count_ + 1;
			}
		}
		else if (save_state == 2)
		{
			if (changed_view_ofs_z(m))
			{
				bprint("m", ftos(m.index), ".view_ofs_z=", ftos(m.view_ofs_z), ";");
				count_ = count_ + 1;
			}
			if (m.d_door_open)
			if (m.d_door_open != 10)
			{
				bprint("m", ftos(m.index), ".d_door_open=", ftos(m.d_door_open), ";");
				count_ = count_ + 2;
			}
			if (m.rj_angles)
			{
				bprint("m", ftos(m.index), ".rj_angles='", ftos(m.rj_angles_x), " ");
				bprint(ftos(m.rj_angles_y), " ", ftos(m.rj_angles_z), "';");
				count_ = count_ + 2;
			}
		}
		else if (save_state == 3)
		{
			if (m.T & SAVED_T)
			{
				bprint("m", ftos(m.index), ".T=", ftos(m.T & SAVED_T), ";");
				count_ = count_ + 1;
			}
		}
		else if (save_state == 4)
		{
			m_P = m.P0;
			Save_m_P("P0");
			m_P = m.P1;
			Save_m_P("P1");
			m_P = m.P2;
			Save_m_P("P2");
			m_P = m.P3;
			Save_m_P("P3");
			m_P = m.P4;
			Save_m_P("P4");
			m_P = m.P5;
			Save_m_P("P5");
			m_P = m.P6;
			Save_m_P("P6");
			m_P = m.P7;
			Save_m_P("P7");
		}
		else if (save_state == 5)
		{
			m_P = m.P0;
			m_D = m.D0;
			Save_m_D("D0");
			Save_m_R(m.R0, "R0");
			m_P = m.P1;
			m_D = m.D1;
			Save_m_D("D1");
			Save_m_R(m.R1, "R1");
			m_P = m.P2;
			m_D = m.D2;
			Save_m_D("D2");
			Save_m_R(m.R2, "R2");
			m_P = m.P3;
			m_D = m.D3;
			Save_m_D("D3");
			Save_m_R(m.R3, "R3");
			m_P = m.P4;
			m_D = m.D4;
			Save_m_D("D4");
			Save_m_R(m.R4, "R4");
			m_P = m.P5;
			m_D = m.D5;
			Save_m_D("D5");
			Save_m_R(m.R5, "R5");
			m_P = m.P6;
			m_D = m.D6;
			Save_m_D("D6");
			Save_m_R(m.R6, "R6");
			m_P = m.P7;
			m_D = m.D7;
			Save_m_D("D7");
			Save_m_R(m.R7, "R7");
		}

		m = m.marker_linkfwd;
		if (count_ >= 8)
		{
			if (save_state < 4 || save_state > 5)
				bprint("\n");
			return;
		}
	}
	if (count_ || pcount)
		bprint("\n");

	if (save_state < 5)
	{
		save_state = save_state + 1;
		if (save_state >= 4)
			pcount = 0;
		m = first_marker;
	}
	else
	{
		SaveGlobals();
		bprint("};\n/* MarkerInfo\n");
		m = first_marker;
		self.think = DumpMarkerInfo;
	}
};

/*
============
DumpMarkerInfo

Dumps a list of all markers with their type and location.
This will allow injecting marker info into .map files
without having to rely on marker ordering.
Also dump any FrB_ID to be able to preserve it.
============
*/
void() DumpMarkerInfo =
{
	local float o_x, o_y, o_z;
	local vector v_temp;

	self.nextthink = 0.001;
	count_ = 0;
	while (m)
	{
		if ((m.classname == "trigger_teleport") ||
			(m.classname == "door") ||
			(m.classname == "func_button") ||
			(m.classname == "trigger_multiple") ||
			(m.classname == "trigger_push"))
		{
			// See PrintGoal, take middle of bounding box to represent 'origin'
			v_temp = (m.mins + m.maxs) * 0.5;
			o_x = rint(v_temp_x);
			o_y = rint(v_temp_y);
			o_z = rint(v_temp_z);
		}
		else
		{
			o_x = rint(m.origin_x);
			o_y = rint(m.origin_y);
			o_z = rint(m.origin_z);
		}
		bprint("m", ftos(m.index), " ", m.classname, " ");
		bprint(ftos(o_x), " ", ftos(o_y), " ", ftos(o_z));
		if (has_embedded_wp)
		if (m.FrB_ID != "")
			bprint(" \"", m.FrB_ID, "\"");
		bprint(";\n");

		// PEBKAC protection.
		if (m.P0.T & T_NOTOUCH)
		if (!(m.P0.T & T_JUMP_HINT))
		if (!(m.D0 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P0.index), "\n");
		if (m.P1.T & T_NOTOUCH)
		if (!(m.P1.T & T_JUMP_HINT))
		if (!(m.D1 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P1.index), "\n");
		if (m.P2.T & T_NOTOUCH)
		if (!(m.P2.T & T_JUMP_HINT))
		if (!(m.D2 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P2.index), "\n");
		if (m.P3.T & T_NOTOUCH)
		if (!(m.P3.T & T_JUMP_HINT))
		if (!(m.D3 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P3.index), "\n");
		if (m.P4.T & T_NOTOUCH)
		if (!(m.P4.T & T_JUMP_HINT))
		if (!(m.D4 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P4.index), "\n");
		if (m.P5.T & T_NOTOUCH)
		if (!(m.P5.T & T_JUMP_HINT))
		if (!(m.D5 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P5.index), "\n");
		if (m.P6.T & T_NOTOUCH)
		if (!(m.P6.T & T_JUMP_HINT))
		if (!(m.D6 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P6.index), "\n");
		if (m.P7.T & T_NOTOUCH)
		if (!(m.P7.T & T_JUMP_HINT))
		if (!(m.D7 & IS_PSEUDO_PATH))
			bprint("ERROR: m", ftos(m.index), " has path to untouchable m", ftos(m.P7.index), "\n");

		count_ = count_ + 1;
		m = m.marker_linkfwd;
		if (count_ >= 10)
		{
			return;
		}
	}

	bprint("*/\n\n");
	m = last_marker;
	remove_self();  // removes save_position
};
/*
============
Waypoint saving routines end here
============
*/

void() HideAllMarkers =
{
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.classname == "marker")
			marker_.model = "";
		else
			remove(marker_.display);
		marker_ = marker_.marker_linkrev;
	}
};

void() DisplayAllMarkers =
{
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.classname == "marker")
			marker_.model = "/";
		else
		{
			virtual_marker = spawn();
			marker_.display = virtual_marker;
			setmodel(virtual_marker, "progs/player.mdl");
		}
		marker_.display.frame = 12;
		marker_ = marker_.marker_linkrev;
	}
};

void() MoveActiveMarker =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	if (active_marker.classname == "marker")
	{
		bprint("active marker moved\n");
		active_marker.origin_x = rint(self.origin_x);
		active_marker.origin_y = rint(self.origin_y);
		active_marker.origin_z = rint(self.origin_z);
		// Must do this to ensure find() uses the new coordinates
		setorigin(active_marker, active_marker.origin);
		UpdateBioHzd(active_marker);
	}
	else
	{
		bprint("Active marker cannot be moved\n");
	}
};

void() VerMoveActiveMarker =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}

	if (active_marker.classname == "marker")
	{
		active_marker.origin_z = rint(self.origin_z);
		setorigin(active_marker, active_marker.origin);
	}
	else if ((active_marker.classname == "func_button") ||
		(active_marker.classname == "trigger_multiple") ||
		(active_marker.classname == "trigger_teleport") ||
		(active_marker.classname == "door") ||
		(active_marker.classname == "trigger_push"))
	{
		active_marker.view_ofs_z = rint(self.origin_z - active_marker.absmin_z);
		active_marker.display.origin_z = rint(self.origin_z);
	}
	else
	{
		bprint("Active marker cannot be moved\n");
		return;
	}
	bprint("active marker vertically moved\n");
	UpdateBioHzd(active_marker);
};

float(entity marker) changed_view_ofs_z =
{
	if ((marker.classname == "func_button") ||
		(marker.classname == "trigger_multiple") ||
		(marker.classname == "trigger_teleport") ||
		(marker.classname == "door") ||
		(marker.classname == "trigger_push"))
	{
		if (marker.view_ofs_z != marker.arrow)
		{
			return TRUE;
		}
	}
	return FALSE;
};

void() print_goal =
{
	if (!goal_index)
		bprint("clear goal");
	else if (goal_index <= NUMBER_GOALS)
		bprint("goal index = ", ftos(goal_index));
	else
		bprint("zone index = ", ftos(goal_index - NUMBER_GOALS));

	bprint("\n");
};

void() IncGoal =
{
	goal_index = goal_index + 1;
	if (goal_index > (NUMBER_GOALS + NUMBER_ZONES))
		goal_index = 0;
	print_goal();
};

void() DecGoal =
{
	goal_index = goal_index - 1;
	if (goal_index < 0)
		goal_index = NUMBER_GOALS + NUMBER_ZONES;
	print_goal();
};

void() PrintGoalZoneIndex =
{
	bprint(ftos(Z_index), " set (total = ", ftos(S_index), ")\n");
};

void() GoalInfo =
{
	local entity marker;

	S_index = 1;
	marker = last_marker;
	while (marker)
	{
		if (marker.G_ == Z_index)
			S_index = S_index + 1;
		marker = marker.marker_linkrev;
	}
};

void() ZoneInfo =
{
	local entity marker;

	S_index = 1;
	marker = last_marker;
	while (marker)
	{
		if (marker.Z_ == Z_index)
			S_index = S_index + 1;
		marker = marker.marker_linkrev;
	}
};

float() IsItem =
{
	marker_ = first_item;
	while (marker_)
	{
		if (marker_ == active_marker)
			return TRUE;
		marker_ = marker_.next;
	}
	return FALSE;
};

void() SetGoal =
{
	if (active_marker)
	{
		if (goal_index <= NUMBER_GOALS)
		{
			if (IsItem())
			{
				active_marker.G_ = 0;
				if (goal_index)
				{
					Z_index = goal_index;
					GoalInfo();
					active_marker.G_ = Z_index;
					bprint("goal ");
					PrintGoalZoneIndex();
				}
				else
				{
					bprint("goal cleared\n");
				}
			}
			else
			{
				bprint("goal must be an item.\n");
			}
		}
		else
		{
			Z_index = goal_index - NUMBER_GOALS;
			active_marker.Z_ = 0;
			ZoneInfo();
			if (S_index <= NUMBER_SUBZONES)
			{
				active_marker.Z_ = Z_index;
				bprint("zone ");
				PrintGoalZoneIndex();
			}
			else
			{
				bprint("Zone full.\n");
			}
		}
	}
	else
	{
		bprint("no active marker\n");
	}
};

void() PrintGoal =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	bprint("m", ftos(active_marker.index));
	if (active_marker.Z_)
		bprint(", Z", ftos(active_marker.Z_));
	if (active_marker.G_)
		bprint(", G", ftos(active_marker.G_));
	bprint(" ");

	if (active_marker.T & T_UNREACHABLE)
		bprint("\xD5");  // U
	if (active_marker.T & T_EXCLUSIVE)
		bprint("\xC5");  // E
	if (active_marker.T & T_WAITLIFT)
		bprint("\xCC");  // L
	if (active_marker.T & T_JUMP_HINT)
		bprint("\xCA");  // J
	if (active_marker.T & T_FORCESLIME)
		bprint("\xD3");  // S
	if (active_marker.T & T_WANTSUIT)
		bprint("\xC2");  // B
	if (active_marker.T & T_FIRE_ON_MATCH_START)
		bprint("\xC6");  // F
	if (active_marker.T & T_NOTOUCH)
		bprint("\xD4");  // T
	if (active_marker.T & T_AIR_TOUCH)
		bprint("\xC1");  // A
	if (active_marker.T & T_DANGER)
		bprint("\xC4");  // D

	if ((active_marker.classname == "trigger_teleport") ||
	    (active_marker.classname == "door") ||
	    (active_marker.classname == "func_button") ||
	    (active_marker.classname == "trigger_multiple") ||
	    (active_marker.classname == "trigger_push"))
	{
		// These markers have no origin because they are brushes.
		// Therefore it is important to rely on the view_ofs in general:
		local vector v_temp = active_marker.absmin + active_marker.view_ofs;
		bprint(" (",
			ftos(rint(v_temp_x)), ",",
			ftos(rint(v_temp_y)), ",",
			ftos(rint(v_temp_z)), ") ");
		// Show vertical position adjustment as well
		local float dz = active_marker.view_ofs_z - active_marker.arrow;
		if (dz > 0) bprint("~z+", ftos(rint(dz)), "  ");
		else if (dz < 0) bprint("~z", ftos(rint(dz)), "  ");
		else bprint("~z=0  ");
	}
	else
	{
		bprint(" (",
		ftos(rint(active_marker.origin_x)), ",",
		ftos(rint(active_marker.origin_y)), ",",
		ftos(rint(active_marker.origin_z)), ")  ");
	}
	bprint(active_marker.classname);
	if (active_marker.classname == "door")
	if (active_marker.d_door_open)
	if (active_marker.d_door_open != 10)
		bprint("  d_d_o ", ftos(active_marker.d_door_open));
	if (has_embedded_wp && active_marker.FrB_ID != "")
		bprint(" \"", active_marker.FrB_ID, "\"");
	bprint("\n");


	if (active_marker.RA0)
		bprint(ftos(active_marker.RA0_time), " ");
	if (active_marker.RA1)
		bprint(ftos(active_marker.RA1_time), " ");
	if (active_marker.RA2)
		bprint(ftos(active_marker.RA2_time), " ");
	if (active_marker.RA3)
		bprint(ftos(active_marker.RA3_time), " ");
	if (active_marker.RA4)
		bprint(ftos(active_marker.RA4_time), " ");
	if (active_marker.RA5)
		bprint(ftos(active_marker.RA5_time), " ");
	if (active_marker.RA6)
		bprint(ftos(active_marker.RA6_time), " ");
	if (active_marker.RA7)
		bprint(ftos(active_marker.RA7_time));
	bprint("\n");

	if (active_marker.RA0)
		bprint("  m", ftos(active_marker.RA0.index), " ");
	if (active_marker.RA1)
		bprint("  m", ftos(active_marker.RA1.index), " ");
	if (active_marker.RA2)
		bprint("  m", ftos(active_marker.RA2.index), " ");
	if (active_marker.RA3)
		bprint("  m", ftos(active_marker.RA3.index), " ");
	if (active_marker.RA4)
		bprint("  m", ftos(active_marker.RA4.index), " ");
	if (active_marker.RA5)
		bprint("  m", ftos(active_marker.RA5.index), " ");
	if (active_marker.RA6)
		bprint("  m", ftos(active_marker.RA6.index), " ");
	if (active_marker.RA7)
		bprint("  m", ftos(active_marker.RA7.index));
	bprint("\n\n");
};

void(float descbits) PrintDLabel =
{
	if (descbits & JUMP_LEDGE)
		bprint("\xCA");  // J
	if (descbits & ROCKET_JUMP)
		bprint("\xD2");  // R
	if (descbits & PRECISE_JUMP)
		bprint("\xD0");  // P
	if (descbits & SLOW_DOWN)
		bprint("\xD3");  // S
	if (descbits & JUST_GO)
		bprint("\xA1");  // !
	if (descbits & NARROW_PATH)
		bprint("\xBD");  // =
	if (descbits & FOCUS_PATH)
		bprint("\xC6");  // F
	if (descbits & WALL_STRAFE)
		bprint("\xD7");  // W
	if (descbits & NEED_SHOOT)
		bprint("\xCE");  // N
	if (descbits & SHOOT_AT)
		bprint("\xE8");  // h
	if (descbits & LINKED_DOOR)
		bprint("\xE4");  // d
};

/*
============
SpikeItDone

Clean up after SpikeIt
============
*/
void() SpikeItDone =
{
	if (self.previous)
		remove(self.previous);
	remove(self);
};

/*
============
SpikeIt

Launch a spike that travels from one entity to another
in 1 second, passing through any obstacles.
If mD is a pseudo-path mode, use a bubble instead.
============
*/
void(entity e_from, entity e_to, float mD, entity garbage) SpikeIt =
{
	entity trail = spawn();
	if ((mD & IS_PSEUDO_PATH) || (e_to.T & T_JUMP_HINT))
		setmodel (trail, "progs/s_bubble.spr");
	else
		setmodel (trail, "progs/spike.mdl");
	setsize (trail, '0 0 0', '0 0 0');
	trail.movetype = MOVETYPE_NOCLIP;
	trail.solid = SOLID_NOT;
	local vector v_from =  e_from.display.origin + '0 0 22';
	local vector v_to =  e_to.display.origin + '0 0 22';
	setorigin(trail, v_from);
	trail.velocity = normalize(v_to - v_from) * vlen(v_to - v_from);
	trail.angles = vectoangles(trail.velocity);
	trail.nextthink = time + 1;
	trail.previous = garbage;
	trail.think = SpikeItDone;
};

/*
============
SpikeItDelayed
SpikeDelayedGo

For invoking SpikeIt with a delay
============
*/
void() SpikeDelayedGo = { SpikeIt(self.previous, self.next, self.D0, self); }

void(entity e_from, entity e_to, float mD, float delay) SpikeItDelayed =
{
	entity delay_me = spawn();
	// slightly abusing some fields that happen to exist
	delay_me.previous = e_from;
	delay_me.next = e_to;
	delay_me.D0 = mD;
	delay_me.think = SpikeDelayedGo;
	delay_me.nextthink = time + delay;
};

/*
============
PrintPathInfo

Print outgoing and incoming paths for the active marker,
and visualize them through flying spikes.
Also makes checking teleport paths so much easier.
============
*/
void() PrintPathInfo =
{
	if (!active_marker)
	{
		bprint("no active marker\n");
		return;
	}
	local float p_count = 0;
	m = active_marker;
	bprint("m", ftos(m.index));
	if (m.Z_) bprint(" (Z", ftos(m.Z_), ")");
	else bprint(" (no zone!)");
	bprint(" paths\nout:");
	if (m.P0) {
		bprint(" m", ftos(m.P0.index));
		PrintDLabel (m.D0);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P0, m.D0, world);
	}
	if (m.P1) {
		bprint(" m", ftos(m.P1.index));
		PrintDLabel (m.D1);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P1, m.D1, world);
	}
	if (m.P2) {
		bprint(" m", ftos(m.P2.index));
		PrintDLabel (m.D2);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P2, m.D2, world);
	}
	if (m.P3) {
		bprint(" m", ftos(m.P3.index));
		PrintDLabel (m.D3);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P3, m.D3, world);
	}
	if (m.P4) {
		bprint(" m", ftos(m.P4.index));
		PrintDLabel (m.D4);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P4, m.D4, world);
	}
	if (m.P5) {
		bprint(" m", ftos(m.P5.index));
		PrintDLabel (m.D5);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P5, m.D5, world);
	}
	if (m.P6) {
		bprint(" m", ftos(m.P6.index));
		PrintDLabel (m.D6);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P6, m.D6, world);
	}
	if (m.P7) {
		bprint(" m", ftos(m.P7.index));
		PrintDLabel (m.D7);
		p_count = p_count + 1;
		SpikeIt(active_marker, m.P7, m.D7, world);
	}
	if (! p_count) bprint(" none\nin: ");
	else bprint(" [", ftos(p_count), "]\nin :");

	p_count = 0;
	m = first_marker;
	while (m)
	{
		if (m.P0 && (m.P0.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D0);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D0, 1);
		}
		else if (m.P1 && (m.P1.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D1);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D1, 1);
		}
		else if (m.P2 && (m.P2.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D2);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D2, 1);
		}
		else if (m.P3 && (m.P3.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D3);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D3, 1);
		}
		else if (m.P4 && (m.P4.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D4);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D4, 1);
		}
		else if (m.P5 && (m.P5.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D5);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D5, 1);
		}
		else if (m.P6 && (m.P6.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D6);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D6, 1);
		}
		else if (m.P7 && (m.P7.index == active_marker.index))
		{
			bprint(" m", ftos(m.index));
			PrintDLabel (m.D7);
			p_count = p_count + 1;
			SpikeItDelayed(m, active_marker, m.D7, 1);
		}
		m = m.marker_linkfwd;
	}
	if (! p_count) bprint(" none\n\n");
	else bprint(" [", ftos(p_count), "]\n\n");
};

/*
============
ToggleManualMode

Main toggle for the waypoint tool.
============
*/
void() ToggleManualMode =
{
	if (manual_mode)
	{
		manual_mode = FALSE;
		HideAllMarkers();
		bprint("Manual mode OFF\n");
	}
	else
	{
		manual_mode = TRUE;
		alt_marker_idx = 0;
		DisplayAllMarkers();
		bprint("Manual mode ON\n");
	}
};

/*
============
ToggleActiveMarker

Sets Static Active Marker mode, which locks the currently
active marker and ignores touching other markers.
============
*/
void() ToggleActiveMarker =
{
	if (mode & STATIC_ACTIVE_MARKER)
	{
		CleanUpTemporaries();
		mode = (mode - STATIC_ACTIVE_MARKER);
		bprint("static active marker OFF\n");
	}
	else
	{
		mode = (mode | STATIC_ACTIVE_MARKER);
		bprint("static active marker ON\n");
	}
};

void() ToggleOneWayMode =
{
	if (mode & ONE_WAY)
	{
		mode = (mode - ONE_WAY);
		bprint("one way mode OFF\n");
	}
	else
	{
		mode = (mode | ONE_WAY);
		bprint("one way mode ON\n");
	}
};

void() UpdateFireOnStart =
{
	if (type_mode & T_FIRE_ON_MATCH_START)
	{
		if (active_marker.classname == "door")
		{
			setorigin (active_marker, active_marker.pos2);
			active_marker.pos1 = active_marker.pos2;
		}
	}
	else if(! type_mode)
	{
		if (active_marker.classname == "door")
		if (active_marker.T & T_FIRE_ON_MATCH_START)
		{
			active_marker.pos1 = active_marker.prev_origin;
			active_marker.origin = active_marker.oldorigin;
			setorigin (active_marker, active_marker.origin);
		}
	}
};

void() ToggleConnectMarkersMode =
{
	if (mode & DISPLAY_TYPE)
	{
		if (!active_marker)
			return;
		if (type_mode)
		{
			active_marker.T = (active_marker.T | type_mode);
			bprint("active marker type SET\n");
			UpdateFireOnStart();
		}
		else
		{
			UpdateFireOnStart();
			active_marker.T = active_marker.T - (active_marker.T & SAVED_T);
			bprint("active marker type CLEARED\n");
			UpdateBioHzd(active_marker);  // in case T_FORCESLIME was cleared on pre-loaded marker
		}
		return;
	}
	if (mode & CONNECT_MARKERS)
	{
		mode = (mode - CONNECT_MARKERS);
		bprint("connect markers mode OFF\n");
	}
	else
	{
		mode = (mode | CONNECT_MARKERS);
		bprint("connect markers mode ON\n");
		if (!(mode & STATIC_ACTIVE_MARKER))
		{
			mode = (mode | STATIC_ACTIVE_MARKER);
			bprint("static active marker ON\n");
		}
	}
};

void() CycleDescriptionMode =
{
	if (mode & DISPLAY_TYPE)
	{
		if (type_mode == 0)
		{
			type_mode = T_UNREACHABLE;
			bprint("unreachable node ON\n");
		}
		else if (type_mode == T_UNREACHABLE)
		{
			type_mode = T_EXCLUSIVE;
			bprint("exclusive node ON\n");
		}
		else if (type_mode == T_EXCLUSIVE)
		{
			type_mode = T_WAITLIFT;
			bprint("wait lift node ON\n");
		}
		else if (type_mode == T_WAITLIFT)
		{
			type_mode = T_JUMP_HINT;
			bprint("jump hint node ON\n");
		}
		else if (type_mode == T_JUMP_HINT)
		{
			type_mode = T_FORCESLIME;
			bprint("slime island node ON\n");
		}
		else if (type_mode == T_FORCESLIME)
		{
			type_mode = T_WANTSUIT;
			bprint("want biosuit node ON\n");
		}
		else if (type_mode == T_WANTSUIT)
		{
			type_mode = T_FIRE_ON_MATCH_START;
			bprint("force node activated ON\n");
		}
		else if (type_mode == T_FIRE_ON_MATCH_START)
		{
			type_mode = T_NOTOUCH;
			bprint("untouchable node ON\n");
		}
		else if (type_mode == T_NOTOUCH)
		{
			type_mode = T_AIR_TOUCH;
			bprint("air touchable node ON\n");
		}
		else if (type_mode == T_AIR_TOUCH)
		{
			type_mode = T_DANGER;
			bprint("danger node ON\n");
		}
		else
		{
			type_mode = 0;
			bprint("type mode OFF / clear marker type\n");
		}
	}
	else if (path_mode == 0)
	{
		path_mode = DISCONNECT_MARKERS;
		bprint("disconnect mode ON\n");
	}
	else if (path_mode == DISCONNECT_MARKERS)
	{
		path_mode = JUMP_LEDGE;
		bprint("jump ledge mode ON\n");
	}
	else if (path_mode == JUMP_LEDGE)
	{
		path_mode = ROCKET_JUMP;
		bprint("rocket jump mode ON\n");
	}
	else if (path_mode == ROCKET_JUMP)
	{
		path_mode = SLOW_PRECISE;
		bprint("slow precise jump mode ON\n");
	}
	else if (path_mode == SLOW_PRECISE)
	{
		path_mode = PRECISE_JUMP;
		bprint("precise jump mode ON\n");
	}
	else if (path_mode == PRECISE_JUMP)
	{
		path_mode = SLOW_DOWN;
		bprint("slow down mode ON\n");
	}
	else if (path_mode == SLOW_DOWN)
	{
		path_mode = JUST_GO;
		bprint("just GO mode ON\n");
	}
	else if (path_mode == JUST_GO)
	{
		path_mode = NARROW_PATH;
		bprint("narrow path mode ON\n");
	}
	else if (path_mode == NARROW_PATH)
	{
		path_mode = FOCUS_PATH;
		bprint("focused path mode ON\n");
	}
	else if (path_mode == FOCUS_PATH)
	{
		path_mode = WALL_STRAFE;
		bprint("wall strafe jump mode ON\n");
	}
	else if (path_mode == WALL_STRAFE)
	{
		path_mode = NEED_SHOOT;
		bprint("need shoot mode ON\n");
	}
	else if (path_mode == NEED_SHOOT)
	{
		path_mode = SHOOT_AT;
		bprint("shoot at trigger mode ON\n");
	}
	else if (path_mode == SHOOT_AT)
	{
		path_mode = LINKED_DOOR;
		bprint("linked door mode ON\n");
	}
	else if (path_mode == LINKED_DOOR)
	{
		path_mode = CLEAR_PATH_MODES;
		bprint("clear all assigned path modes ON\n");
	}
	else if (path_mode == CLEAR_PATH_MODES)
	{
		path_mode = REVERSIBLE;
		bprint("reversible display mode ON\n");
	}
	else if (path_mode == REVERSIBLE)
	{
		path_mode = WATER_PATH;
		bprint("water path display mode ON\n");
	}
	else
	{
		path_mode = 0;
		bprint("regular path mode\n");
	}
};

/* To be able to select between markers very close to each other, or overlap.
 * The worst case I have seen is 4 overlapping health packs in 'hohoho', and
 * I hope this is the maximum. Only works in closest marker mode. */
void() CycleAltMarker =
{
	alt_marker_idx = alt_marker_idx + 1;
	if (alt_marker_idx > 3)
		alt_marker_idx = 0;
	bprint("closest marker mode: ");
	if (alt_marker_idx == 0)
		bprint("first nearest\n");
	else
	{
		bprint("next nearest ", ftos(alt_marker_idx), "\n");
	}
};

void() DefaultMarkerMode =
{
	type_mode = 0;
	path_mode = 0;
	// Preserve CMM mode because it is unintuitive to reset it
	if (mode & CLOSEST_MARKER)
		mode = CLOSEST_MARKER;
	else
		mode = 0;
	// but, do reset next nearest
	alt_marker_idx = 0;
	CleanUpTemporaries();
	bprint("default marker mode\n");
};

void() ToggleClosestMarkerMode =
{
	if (mode & CLOSEST_MARKER)
	{
		mode = (mode - CLOSEST_MARKER);
		bprint("Closest marker mode OFF\n");
	}
	else
	{
		mode = (mode | CLOSEST_MARKER);
		bprint("Closest marker mode ON\n");
	}
};

void() DisplayTravelTime =
{
	mode = (mode | DISPLAY_TRAVEL_TIME);
};

void() DisplayReachable =
{
	mode = (mode | DISPLAY_REACHABLE);
};

void() CycleDisplayMode =
{
	if (mode & DISPLAY_ZONE)
	{
		mode = ((mode - DISPLAY_ZONE) | DISPLAY_TYPE);
		bprint("Display type ON\n");
	}
	else if (mode & DISPLAY_TYPE)
	{
		mode = ((mode - DISPLAY_TYPE) | DISPLAY_BIOHZD);
		bprint("Display biohazard ON\n");
	}
	else if (mode & DISPLAY_BIOHZD)
	{
		mode = ((mode - DISPLAY_BIOHZD) | DISPLAY_RUNAWAY);
		bprint("Display runaway ON\n");
	}
	else if (mode & DISPLAY_RUNAWAY)
	{
		mode = (mode - DISPLAY_RUNAWAY);
		bprint("Display path ON\n");
	}
	else
	{
		mode = (mode | DISPLAY_ZONE);
		bprint("Display zone ON\n");
	}
};

void() MoveToActiveMarker =
{
	if (!active_marker)
	{
		bprint("No active marker\n");
		return;
	}
	setorigin(self, (((active_marker.absmin + active_marker.view_ofs) + '0 0 22') - self.view_ofs));
};

/*
============
CheckAllZones

If a marker lacks a zone, move towards it.
When already on such marker, move to the next.
Needs noclip to allow moving to obstructed markers.
============
*/
void() CheckAllZones =
{
	local float exit_next = 0;
	local entity first_bad = world;
	local entity last_bad = world;

	marker_ = last_marker;
	while (marker_)
	{
		if (!marker_.Z_)
		{
			if (! first_bad) first_bad = marker_;
			last_bad = marker_;
			if (exit_next) break;
			if (self.origin == ((marker_.absmin + marker_.view_ofs) + '0 0 22') - self.view_ofs)
				exit_next = 1;
		}
		marker_ = marker_.marker_linkrev;
	}

	if (last_bad)
	{
		Deselect(active_marker);
		if (marker_)  // exited early
			active_marker = last_bad;
		else  // looped over all, on last marker or none
			active_marker = first_bad;
		bprint("Zone missing\n");
		MoveToActiveMarker();
		return;
	}
	bprint("Zones completed\n");
};

/*
============
FindZone

Find any marker of the given zone.
============
*/
float(float findZ) FindZone =
{
	marker_ = last_marker;
	while (marker_)
	{
		if (marker_.Z_ == findZ)
		{
			Deselect(active_marker);
			active_marker = marker_;
			MoveToActiveMarker();
			return TRUE;
		}
		marker_ = marker_.marker_linkrev;
	}
	return FALSE;
};

/*
============
FindNextSameGoal

Move towards the next item marker that has goal findG (or none if 0),
starting from either skipEnt, or any item that has the exact same
coordinates as the 'player.'
Needs NOCLIP to allow moving to obstructed markers.
============
*/
float(float findG, entity skipEnt) FindNextSameGoal =
{
	local float exit_next = 0;
	local entity first_match = world;
	local entity last_match = world;

	marker_ = first_item;
	while (marker_)
	{
		if (marker_.G_ == findG)
		{
			if (! first_match) first_match = marker_;
			last_match = marker_;
			if (exit_next) break;
			if (skipEnt != world)
			{
				if (marker_ == skipEnt)
					exit_next = 1;
			}
			else if(self.origin == ((marker_.absmin + marker_.view_ofs) + '0 0 22') - self.view_ofs)
				exit_next = 1;
		}
		marker_ = marker_.next;
	}

	if (last_match)
	{
		Deselect(active_marker);
		if (marker_)  // exited early
			active_marker = last_match;
		else  // looped over all, on last marker or none
			active_marker = first_match;
		MoveToActiveMarker();
		return TRUE;
	}
	return FALSE;
};

/*
============
CheckAllGoals

If an item marker lacks a goal, move towards it.
When already on such marker, move to the next.
============
*/
void() CheckAllGoals =
{
	if (FindNextSameGoal(0, world))
		bprint("Goal missing\n");
	else
		bprint("Goals completed\n");
};

/*
============
FindNextGoal

If active marker is item with assigned goal,
move to next marker that has the same goal.
Otherwise, print the lowest unused goal number, if any.
============
*/
void() FindNextGoal =
{
	local float lastG = 0;
	local entity last_active = active_marker;

	if (active_marker)
	if (active_marker.G_)
		lastG = active_marker.G_;

	if (lastG)
	{
		if (FindNextSameGoal(lastG, active_marker))
		{
			if (active_marker == last_active)
				bprint("Only item with G");
			else
				bprint("Next item with G");
			bprint(ftos(lastG), " is m", ftos(active_marker.index), "  ", active_marker.classname, "\n");
		}
		else
			bprint("Something impossible happened\n");
	}
	else
	{
		// Find the next unused goal number.
		// Oh, the joys of implementing stuff like this in a language without even arrays
		local float fun_with_bits = 0;
		marker_ = first_item;
		while (marker_)
		{
			if (marker_.G_ == 1) fun_with_bits = (fun_with_bits | 1);
			else if (marker_.G_ == 2) fun_with_bits = (fun_with_bits | 2);
			else if (marker_.G_ == 3) fun_with_bits = (fun_with_bits | 4);
			else if (marker_.G_ == 4) fun_with_bits = (fun_with_bits | 8);
			else if (marker_.G_ == 5) fun_with_bits = (fun_with_bits | 16);
			else if (marker_.G_ == 6) fun_with_bits = (fun_with_bits | 32);
			else if (marker_.G_ == 7) fun_with_bits = (fun_with_bits | 64);
			else if (marker_.G_ == 8) fun_with_bits = (fun_with_bits | 128);
			else if (marker_.G_ == 9) fun_with_bits = (fun_with_bits | 256);
			else if (marker_.G_ == 10) fun_with_bits = (fun_with_bits | 512);
			else if (marker_.G_ == 11) fun_with_bits = (fun_with_bits | 1024);
			else if (marker_.G_ == 12) fun_with_bits = (fun_with_bits | 2048);
			else if (marker_.G_ == 13) fun_with_bits = (fun_with_bits | 4096);
			else if (marker_.G_ == 14) fun_with_bits = (fun_with_bits | 8192);
			else if (marker_.G_ == 15) fun_with_bits = (fun_with_bits | 16384);
			else if (marker_.G_ == 16) fun_with_bits = (fun_with_bits | 32768);
			else if (marker_.G_ == 17) fun_with_bits = (fun_with_bits | 65536);
			else if (marker_.G_ == 18) fun_with_bits = (fun_with_bits | 131072);
			else if (marker_.G_ == 19) fun_with_bits = (fun_with_bits | 262144);
			else if (marker_.G_ == 20) fun_with_bits = (fun_with_bits | 524288);
			else if (marker_.G_ == 21) fun_with_bits = (fun_with_bits | 1048576);
			else if (marker_.G_ == 22) fun_with_bits = (fun_with_bits | 2097152);
			else if (marker_.G_ == 23) fun_with_bits = (fun_with_bits | 4194304);
			else if (marker_.G_ == 24) fun_with_bits = (fun_with_bits | 8388608);
			marker_ = marker_.next;
		}
		if (! (fun_with_bits & 1)) lastG = 0;
		else if (! (fun_with_bits & 2)) lastG = 1;
		else if (! (fun_with_bits & 4)) lastG = 2;
		else if (! (fun_with_bits & 8)) lastG = 3;
		else if (! (fun_with_bits & 16)) lastG = 4;
		else if (! (fun_with_bits & 32)) lastG = 5;
		else if (! (fun_with_bits & 64)) lastG = 6;
		else if (! (fun_with_bits & 128)) lastG = 7;
		else if (! (fun_with_bits & 256)) lastG = 8;
		else if (! (fun_with_bits & 512)) lastG = 9;
		else if (! (fun_with_bits & 1024)) lastG = 10;
		else if (! (fun_with_bits & 2048)) lastG = 11;
		else if (! (fun_with_bits & 4096)) lastG = 12;
		else if (! (fun_with_bits & 8192)) lastG = 13;
		else if (! (fun_with_bits & 16384)) lastG = 14;
		else if (! (fun_with_bits & 32768)) lastG = 15;
		else if (! (fun_with_bits & 65536)) lastG = 16;
		else if (! (fun_with_bits & 131072)) lastG = 17;
		else if (! (fun_with_bits & 262144)) lastG = 18;
		else if (! (fun_with_bits & 524288)) lastG = 19;
		else if (! (fun_with_bits & 1048576)) lastG = 20;
		else if (! (fun_with_bits & 2097152)) lastG = 21;
		else if (! (fun_with_bits & 4194304)) lastG = 22;
		else if (! (fun_with_bits & 8388608)) lastG = 23;
		else lastG = 24;
		if (lastG < 24)
			bprint("Next unused goal is G", ftos(1 + lastG), "\n");
		else
			bprint("All goal numbers are being used\n");
	}
};

/*
============
FindNextSameItem

If active marker is item, move to next marker of same item type.
Otherwise, find first item with currently selected goal or zone.
As usual, NOCLIP is recommended.
============
*/
void() FindNextSameItem =
{
	local string cls = active_marker.classname;
	if (! active_marker || cls == "marker")
	{
		if (goal_index > 24)
		{
			if (FindZone(goal_index - 24))
				bprint("m", ftos(active_marker.index), " is in Z", ftos(goal_index - 24), "\n");
			else
				bprint("nothing is in Z", ftos(goal_index - 24), "\n");
		}
		else if(goal_index)
		{
			if (FindNextSameGoal(goal_index, world))
				bprint("m", ftos(active_marker.index), "  ", active_marker.classname, " has G", ftos(goal_index), "\n");
			else
				bprint("no item has G", ftos(goal_index), "\n");
		}
		else
			bprint("No goal or zone number selected\n");
		return;
	}

	local entity found = world;
	marker_ = active_marker.marker_linkfwd;
	while (! found)
	{
		if (marker_ == active_marker) {
			break;
		}
		if (marker_.classname == cls)
		{
			found = marker_;
		}
		marker_ = marker_.marker_linkfwd;
		if(! marker_)
		{
			marker_ = first_marker;
		}
	}

	if (! found)
	{
		bprint("Only 1 ", cls, " in this map\n");
		return;
	}
	bprint("Next ", cls, " is m", ftos(found.index));
	if(found.Z_)
		bprint("  Z", ftos(found.Z_));
	if(found.G_)
		bprint("  G", ftos(found.G_));
	bprint("\n");
	Deselect(active_marker);
	active_marker = found;
	MoveToActiveMarker();
};

void() PrintDebugInfo =
{
	local float a_pit = rint(self.angles_x * -3);
	local float a_yaw = rint(self.angles_y);
	bprint("pos ", vtos(self.origin), " p=", ftos(a_pit), " y=", ftos(a_yaw));
	if ((mode & STATIC_ACTIVE_MARKER) && active_marker)
		bprint(" d ", ftos(vlen(self.origin - active_marker.origin)));
	bprint("\n");
	if (has_embedded_wp) bprint("Embedded WP loaded\n");
	else if (map_lacks_waypoints) bprint("No WP loaded\n");
	else bprint("Compiled WP loaded\n");
};

void() SetIntermission =
{
	interm_origin_x = rint(self.origin_x);
	interm_origin_y = rint(self.origin_y);
	interm_origin_z = rint(self.origin_z + 22);  // eyes are 22u above origin
	interm_mangle_x = rint(self.angles_x * -3);
	interm_mangle_y = rint(self.angles_y);
	interm_mangle_z = 0;  // if you want this custom, edit the QC dump
	bprint("Custom intermission set to ", vtos(interm_origin), "; ", vtos(interm_mangle), "\n");
};

// Bait for bots, useful to test unreachable markers
void() DropAQuad =
{
	self.super_damage_finished = time + 60;
	drop_artifact_super_damage();
	item.velocity = '0 0 0';
};

// Make the player light up to see better in dark spots
void() FlashLight =
{
	if (self.effects & EF_DIMLIGHT)
		self.effects = self.aiment.effects = self.effects & NOT_EF_DIMLIGHT;
	else
		self.effects = self.aiment.effects = self.effects | EF_DIMLIGHT;
	msg_entity = self;
	sound (CHAN_BODY, "buttons/switch02.wav", 0.5, ATTN_NORM);
}

// Impulses have changed compared to the old waypoint tool distributed by Mick,
// and several new ones have been added.
void() ManualImpulseCommands =
{
	if (impulse_ == IMP_TOGGLE_MANUAL)  // `O` or `3`
		ToggleManualMode();
	else if(!manual_mode)
		return;

	if (impulse_ == 161)       // F1
		SaveMarkers();
	else if (impulse_ == 162)  // MOUSE1 or `3`
		SpawnNewMarker();
	else if (impulse_ == 163)  // `G` or `9`
		DefaultMarkerMode();
	else if (impulse_ == 164)  // `F` or `5`
		ToggleClosestMarkerMode();
	else if (impulse_ == 165)  // `L` or `0`
		CycleAltMarker();
	else if (impulse_ == 166)  // TAB or `I`
		ToggleActiveMarker();
	else if (impulse_ == 167)  // `P`
		RemoveActiveMarker();
	else if (impulse_ == 168)  // `H`
		DisableActiveMarker();
	else if (impulse_ == 169)  // `J` or `6`
		ToggleOneWayMode();
	else if (impulse_ == 170)  // MOUSE2 or `4`
		ToggleConnectMarkersMode();
	else if (impulse_ == 171)  // `K`
		TeleportAutoConnect();
	else if (impulse_ == 172)  // `T`
		ClearActiveMarker();
	else if (impulse_ == 173)  // `Y`
		MoveActiveMarker();
	else if (impulse_ == 174)  // `U`
		VerMoveActiveMarker();
	else if (impulse_ == 175)  // `E`
		MoveToActiveMarker();
	else if (impulse_ == 176)  // MWHEELUP or `2`
		IncGoal();
	else if (impulse_ == 177)  // MWHEELDOWN or `1`
		DecGoal();
	else if (impulse_ == 178)  // ENTER or `Q`
		SetGoal();
	else if (impulse_ == 179)  // `C` or `8`
		PrintGoal();
	else if (impulse_ == 180)  // `R`
		PrintPathInfo();
	else if (impulse_ == 181)  // `V` or `7`
		CycleDescriptionMode();
	else if (impulse_ == 182)  // `Z`
		CycleDisplayMode();
	else if (impulse_ == 183)  // `B`
		DisplayTravelTime();
	else if (impulse_ == 184)  // `X`
		DisplayReachable();
	else if (impulse_ == 185)  // `N`
		CheckAllGoals();
	else if (impulse_ == 186)  // `M`
		CheckAllZones();
	else if (impulse_ == 187)  // `,`
		FindNextGoal();
	else if (impulse_ == 188)  // `;`
		FindNextSameItem();
	else if (impulse_ == 189)  // `.`
		SetDoorDOpen();
	else if (impulse_ == 190)  // `/`
		PrintDebugInfo();
	else if (impulse_ == 191)  // `-`
		SetGoalOverride();
	else if (impulse_ == 192)  // `'`
		SetIntermission();
	else if (impulse_ == 193)  // currently no key
		ToggleWaypointRJ();
	else if (impulse_ == 194)  // currently no key
		DropAQuad();
	else if (impulse_ == 195)  // F6
		FlashLight();
};

#endif

