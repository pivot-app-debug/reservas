// deno test supabase/functions/api/social_restricciones_test.ts
import { _normalizarRestriccion, _restriccionesComida, _unificarRestricciones } from './social.ts';

function igual(a: unknown, b: unknown, msg = '') {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${msg} esperado ${JSON.stringify(b)}, vino ${JSON.stringify(a)}`);
}

Deno.test('Intolerancia a la lactosa y Lactosa dan un solo término', () => {
  igual(_normalizarRestriccion('Intolerancia a la lactosa'), 'Lactosa');
  igual(_normalizarRestriccion('Lactosa'), 'Lactosa');
  igual(_normalizarRestriccion('alergia a la lactosa'), 'Lactosa');
  igual(_normalizarRestriccion('sin lactosa'), 'Lactosa');
  igual(_unificarRestricciones(['Intolerancia a la lactosa', 'Lactosa', 'Alergia a la lactosa']), ['Lactosa']);
});

Deno.test('variantes de gluten, maní, soya, dietas y términos desconocidos', () => {
  igual(_normalizarRestriccion('Celiaquía'), 'Gluten');
  igual(_normalizarRestriccion('celíaco'), 'Gluten');
  igual(_normalizarRestriccion('celíaca'), 'Gluten');
  igual(_normalizarRestriccion('Intolerancia al gluten'), 'Gluten');
  igual(_normalizarRestriccion('sin gluten'), 'Gluten');
  igual(_normalizarRestriccion('Cacahuate'), 'Maní');
  igual(_normalizarRestriccion('cacahuete'), 'Maní');
  igual(_normalizarRestriccion('maní'), 'Maní');
  igual(_normalizarRestriccion('huevo'), 'Huevo');
  igual(_normalizarRestriccion('Alérgico a los mariscos'), 'Mariscos');
  igual(_normalizarRestriccion('pescado'), 'Pescado');
  igual(_normalizarRestriccion('soya'), 'Soja');
  igual(_normalizarRestriccion('mostaza'), 'Mostaza');
  igual(_normalizarRestriccion('Sésamo'), 'Sésamo');
  igual(_normalizarRestriccion('sulfitos'), 'Sulfitos');
  igual(_normalizarRestriccion('Alergia a los frutos secos'), 'Frutos secos');
  igual(_normalizarRestriccion('No come huevo'), 'Huevo');
  igual(_normalizarRestriccion('Sensible a la lactosa'), 'Lactosa');
  igual(_normalizarRestriccion('vegetariano'), 'Vegetariana');
  igual(_normalizarRestriccion('Vegana'), 'Vegana');
  igual(_normalizarRestriccion('Alergia a la cebolla'), 'Cebolla');
  igual(_normalizarRestriccion('cebolla'), 'Cebolla');
  igual(_unificarRestricciones(['Alergia a la cebolla', 'cebolla']), ['Cebolla']);
  igual(_normalizarRestriccion('Sin restricciones'), '');
  igual(_normalizarRestriccion('sin nada'), '');
  igual(_normalizarRestriccion(''), '');
});

Deno.test('la comida unifica las dos fuentes y no se rompe si un +1 no tiene restricciones', () => {
  const asisten = new Set(['anfitriona']);
  const filas = [
    {
      username: 'ana', dieta: '', alergias: '', alergias_desc: '',
      comida_eventos: JSON.stringify({ restricciones: ['Intolerancia a la lactosa'] }),
    },
    {
      username: 'beto', dieta: '', alergias: 'sí', alergias_desc: 'Frutos secos',
      comida_eventos: JSON.stringify({ alergias: ['Frutos secos'], restricciones: [] }),
    },
  ];
  const invitados = [
    { id: '1', anfitrion: 'anfitriona', nombre: 'Sin datos' },
    { id: '2', anfitrion: 'anfitriona', nombre: 'Con nulo', restricciones: null },
    { id: '3', anfitrion: 'anfitriona', nombre: 'Con datos', restricciones: 'Lactosa, gluten\nsin gluten' },
    { id: '4', anfitrion: 'anfitriona', nombre: 'No va', asiste: false, restricciones: 'Maní' },
    { id: '5', anfitrion: 'no_va', nombre: 'Asiste igual', asiste: true, restricciones: 'Huevo' },
    { id: '6', anfitrion: 'no_va', nombre: 'Sigue a su anfitrión', restricciones: 'Soja' },
  ];
  igual(_restriccionesComida(filas, invitados, asisten), ['Lactosa', 'Frutos secos', 'Gluten', 'Huevo']);
});
