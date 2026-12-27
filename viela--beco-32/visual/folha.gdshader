shader_type spatial;
// Folhas, mato e alambrado: vistos dos dois lados e com furos. Separado porque o recorte custa mais no celular.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#define RECORTE
#include "superficie.gdshaderinc"
