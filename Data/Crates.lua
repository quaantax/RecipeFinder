-- ARCHIVO GENERADO por tools/build-crates.js. No editar a mano.
-- Data from ForeverDB.net (https://foreverdb.net), /merchants-favor. GPL-3.0; reuse requires this credit.
local ADDON_NAME, ns = ...
ns.Data = ns.Data or {}
local D = ns.Data

-- [itemID de la caja] = { name (inglés), tier (1 aprendiz ... 4 artesano), level (para usarla),
--   bundles = { itemID, cantidad, itemID, cantidad, ... }: se llena con uno cualquiera de esos lotes }
D.crates = {
    [248682] = { name = "Waylaid Crate: Apprentice Herbs", tier = 1, level = 10, bundles = { 2447, 20, 765, 20, 2449, 10, 785, 10, 2450, 10 } },
    [248683] = { name = "Waylaid Crate: Apprentice Ore", tier = 1, level = 10, bundles = { 2770, 20, 2771, 20 } },
    [248684] = { name = "Waylaid Crate: Apprentice Textiles", tier = 1, level = 10, bundles = { 2589, 40, 2318, 20 } },
    [248685] = { name = "Waylaid Crate: Apprentice Curiosities", tier = 1, level = 10, bundles = { 10940, 20, 10939, 4, 10978, 6, 11084, 2 } },
    [248702] = { name = "Waylaid Crate: Apprentice Fabrics", tier = 1, level = 10, bundles = { 4231, 2, 2996, 20 } },
    [248703] = { name = "Waylaid Crate: Apprentice Ingots", tier = 1, level = 10, bundles = { 2840, 20, 3576, 20, 2841, 10 } },
    [248704] = { name = "Waylaid Crate: Apprentice Parts", tier = 1, level = 10, bundles = { 4359, 16, 4361, 16, 4363, 4 } },
    [248686] = { name = "Waylaid Crate: Journeyman Herbs", tier = 2, level = 10, bundles = { 3820, 10, 2453, 10, 3355, 10, 3369, 10, 3356, 10 } },
    [248687] = { name = "Waylaid Crate: Journeyman Ore", tier = 2, level = 10, bundles = { 2775, 10, 2772, 20 } },
    [248688] = { name = "Waylaid Crate: Journeyman Textiles", tier = 2, level = 10, bundles = { 2592, 20, 4306, 40, 2319, 20 } },
    [248689] = { name = "Waylaid Crate: Journeyman Curiosities", tier = 2, level = 10, bundles = { 11083, 20, 11082, 4, 11138, 6, 11139, 2 } },
    [248705] = { name = "Waylaid Crate: Journeyman Fabrics", tier = 2, level = 10, bundles = { 2997, 6, 4305, 10, 4233, 2 } },
    [248706] = { name = "Waylaid Crate: Journeyman Ingots", tier = 2, level = 10, bundles = { 2842, 10, 3575, 20 } },
    [248707] = { name = "Waylaid Crate: Journeyman Parts", tier = 2, level = 10, bundles = { 4371, 8, 4375, 7, 4382, 4, 10558, 45 } },
    [248690] = { name = "Waylaid Crate: Earthly Expert Herbs", tier = 3, level = 20, bundles = { 3357, 20, 3818, 10, 3821, 10, 3358, 10 } },
    [248691] = { name = "Waylaid Crate: Flowering Expert Herbs", tier = 3, level = 20, bundles = { 3819, 10, 4625, 10, 8831, 20, 8836, 10 } },
    [248692] = { name = "Waylaid Crate: Expert Ore", tier = 3, level = 20, bundles = { 2776, 10, 3858, 20 } },
    [248693] = { name = "Waylaid Crate: Expert Textiles", tier = 3, level = 20, bundles = { 4338, 40, 4234, 20 } },
    [248694] = { name = "Waylaid Crate: Expert Curiosities", tier = 3, level = 20, bundles = { 11137, 20, 11135, 4, 11177, 6, 11178, 2 } },
    [248708] = { name = "Waylaid Crate: Expert Fabrics", tier = 3, level = 20, bundles = { 4339, 8, 4236, 2 } },
    [248709] = { name = "Waylaid Crate: Expert Ingots", tier = 3, level = 20, bundles = { 3860, 20, 3859, 15, 3577, 10 } },
    [248710] = { name = "Waylaid Crate: Expert Parts", tier = 3, level = 20, bundles = { 4387, 8, 10559, 5, 10560, 12, 10561, 5 } },
    [248695] = { name = "Waylaid Crate: Earthly Artisan Herbs", tier = 4, level = 35, bundles = { 13464, 10, 8838, 20, 8839, 10, 8845, 10, 8846, 10 } },
    [248696] = { name = "Waylaid Crate: Flowering Artisan Herbs", tier = 4, level = 35, bundles = { 13463, 20, 13465, 20, 13466, 20, 13467, 20 } },
    [248697] = { name = "Waylaid Crate: Artisan Ore", tier = 4, level = 35, bundles = { 7911, 10, 10620, 20, 11370, 20 } },
    [248698] = { name = "Waylaid Crate: Artisan Textiles", tier = 4, level = 35, bundles = { 14047, 40, 4304, 20, 8170, 20 } },
    [248699] = { name = "Waylaid Crate: Artisan Curiosities", tier = 4, level = 35, bundles = { 11176, 20, 11175, 4, 14343, 6, 14344, 2 } },
    [248711] = { name = "Waylaid Crate: Artisan Fabrics", tier = 4, level = 35, bundles = { 14048, 8, 8172, 2 } },
    [248712] = { name = "Waylaid Crate: Artisan Ingots", tier = 4, level = 35, bundles = { 11371, 2, 6037, 10, 12359, 20 } },
    [248713] = { name = "Waylaid Crate: Artisan Parts", tier = 4, level = 35, bundles = { 15994, 5, 18631, 5, 16000, 2 } },
}

-- [itemID de la caja sellada] = { tier, quality }: la caja llena, que se entrega por Favor.
D.sealedCrates = {
    [248765] = { tier = 1, quality = 1 },
    [248766] = { tier = 2, quality = 1 },
    [248767] = { tier = 3, quality = 1 },
    [248768] = { tier = 4, quality = 1 },
    [248769] = { tier = 5, quality = 1 },
    [248770] = { tier = 1, quality = 2 },
    [248771] = { tier = 2, quality = 2 },
    [248772] = { tier = 3, quality = 2 },
    [248773] = { tier = 4, quality = 2 },
    [248774] = { tier = 5, quality = 2 },
    [248775] = { tier = 1, quality = 3 },
    [248776] = { tier = 2, quality = 3 },
    [248777] = { tier = 3, quality = 3 },
    [248778] = { tier = 4, quality = 3 },
    [248779] = { tier = 5, quality = 3 },
}
