// Parametric Light Diffuser - 45° Supportless Retaining Lip, 3.5" Bottom, 1/8" Shell
// All dimensions in millimeters (1 in = 25.4 mm)

/* [Shell & Ends] */
shell_thickness_in   = 0.125;   // 1/8" = 3.175 mm uniform shell thickness
open_bottom          = true;    // true = open bottom; false = closed bottom
open_top             = true;    // true = open top bore; false = closed cap over top bore

/* [Bottom Opening & Bulge] */
bottom_open_dia_in   = 3.50;    // 3.5" = 88.9 mm outer diameter at bottom opening
total_length_in      = 4.00;    // Overall part height (4" per spec)
bulge_dia_mm         = 102.0;   // Outer diameter at widest middle bulge (~4.02")
bulge_pos_ratio      = 0.50;    // Position of bulge peak between bottom and neck (0.50 = center)
bulge_curve_steps    = 36;      // Curve resolution along each half of the bulge

/* [Top Neck & 45° Retaining Lip] */
top_neck_height_in   = 1.00;    // 1.0" = 25.4 mm straight cylindrical neck at top
top_neck_dia_in      = 2.50;    // Neck outer diameter (fits 2.5" fixture opening)
top_lip_radial_in    = 0.125;   // 1/8" = 3.175 mm radial lip overhang (45° = 3.175 mm rise)
lip_top_flat_mm      = 1.0;     // Short vertical rim at very top edge (0 for sharp peak)

/* [Preview & Resolution] */
cutaway_view         = false;   // false = full uncut part; true = half section
$fn                  = 128;

// Derived dimensions
shell_thickness = shell_thickness_in * 25.4; // 3.175 mm (1/8")
bottom_open_r   = bottom_open_dia_in * 25.4 / 2; // 44.45 mm (1.75" radius)
neck_outer_r    = top_neck_dia_in * 25.4 / 2;    // 31.75 mm (1.25" radius)
top_neck_h      = top_neck_height_in * 25.4; // 25.4 mm (1")
top_lip_r       = top_lip_radial_in * 25.4;  // 3.175 mm (1/8")
total_length    = total_length_in * 25.4;    // 101.6 mm (4")

// 45° overhang means vertical rise equals radial overhang (top_lip_r)
lip_bevel_h     = top_lip_r;
lip_top_z       = max(total_length - lip_top_flat_mm, total_length - lip_bevel_h);
lip_start_z     = max(total_length - lip_bevel_h - lip_top_flat_mm, 1.0);
neck_start_z    = max(10.0, total_length - top_neck_h);
z_bulge         = neck_start_z * bulge_pos_ratio;

// Smooth ease-in-out factor t in [0, 1] -> [0, 1] using cosine interpolation
function smooth_t(t) = 0.5 - 0.5 * cos(180 * t);

// Outer radius along lower body from z = 0 up to z = neck_start_z, landing smoothly on neck_outer_r
function outer_body_radius(z) =
    let(
        r_base  = bottom_open_r,
        r_bulge = max(max(r_base, neck_outer_r), bulge_dia_mm / 2),
        r_top_b = neck_outer_r
    )
    (z <= z_bulge)
        ? r_base + (r_bulge - r_base) * smooth_t(max(0, min(1, z / max(0.001, z_bulge))))
        : r_top_b + (r_bulge - r_top_b) * smooth_t(max(0, min(1, (neck_start_z - z) / max(0.001, neck_start_z - z_bulge))));

// Build outer profile points [x, z] from bottom (z=0) to top of lip (z=total_length)
function outer_profile_pts() =
    let(
        r_neck_lip = neck_outer_r + top_lip_r,
        lower_pts  = [
            for (i = [0 : bulge_curve_steps])
                let(
                    f = i / bulge_curve_steps,
                    z = z_bulge * f
                )
                [outer_body_radius(z), z]
        ],
        upper_pts  = [
            for (i = [1 : bulge_curve_steps])
                let(
                    f = i / bulge_curve_steps,
                    z = z_bulge + (neck_start_z - z_bulge) * f
                )
                [outer_body_radius(z), z]
        ],
        neck_pts   = concat(
            [[neck_outer_r, lip_start_z], [r_neck_lip, lip_top_z]],
            (lip_top_flat_mm > 0) ? [[r_neck_lip, total_length]] : []
        )
    )
    concat(lower_pts, upper_pts, neck_pts);

// Build inner wall points [x, z] offset inward by shell_thickness from the outer contour
function inner_profile_pts() =
    let(
        r_inner_neck = max(1.0, neck_outer_r - shell_thickness),
        lower_pts    = [
            for (i = [0 : bulge_curve_steps])
                let(
                    f = i / bulge_curve_steps,
                    z = z_bulge * f
                )
                [max(1.0, outer_body_radius(z) - shell_thickness), z]
        ],
        upper_pts    = [
            for (i = [1 : bulge_curve_steps])
                let(
                    f = i / bulge_curve_steps,
                    z = z_bulge + (neck_start_z - z_bulge) * f
                )
                [max(1.0, outer_body_radius(z) - shell_thickness), z]
        ],
        neck_pts     = [
            [r_inner_neck, lip_start_z],
            [r_inner_neck, total_length]
        ]
    )
    concat(lower_pts, upper_pts, neck_pts);

// Closed 2D wall cross-section (x >= 0) so revolving creates a single solid connected shell
module connected_shell_2d() {
    out_pts    = outer_profile_pts();
    in_pts     = inner_profile_pts();
    r_top_in   = in_pts[len(in_pts) - 1][0];
    r_top_out  = out_pts[len(out_pts) - 1][0];

    top_cap_pts = open_top
        ? []
        : [
            [r_top_out, total_length],
            [r_top_in,  total_length]
          ];

    bot_cap_pts = open_bottom
        ? []
        : [
            [in_pts[0][0],  0],
            [out_pts[0][0], 0]
          ];

    reversed_in_pts = [
        for (i = [len(in_pts) - 1 : -1 : 0])
            in_pts[i]
    ];

    polygon(points = concat(out_pts, top_cap_pts, reversed_in_pts, bot_cap_pts));
}

module diffuser_shell() {
    difference() {
        rotate_extrude(convexity = 8)
            connected_shell_2d();

        if (cutaway_view) {
            translate([0, -total_length * 1.5, -10])
                cube([total_length * 2, total_length * 3, total_length + 20]);
        }
    }
}

diffuser_shell();
