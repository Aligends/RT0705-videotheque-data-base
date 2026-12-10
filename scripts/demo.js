// Charge les données de démonstration (demo/videotheque_demo.json). Chargé par
// migrer.js quand DONNEES_DEMO=1.
//
// Le chargement est rejouable : il n'a lieu qu'une fois par version du fichier
// (empreinte notée dans la collection « migrations ») et n'efface ni ne
// duplique rien.
//   - Un membre est reconnu à son adresse, un genre à son nom (casse ignorée),
//     un film à son titre et à son année.
//   - Sur une base neuve, les films reçoivent les identifiants 1, 2, 3... dans
//     l'ordre du fichier, et les prêts dans l'ordre chronologique.
//   - Un film déjà présent garde ses valeurs : seules les valeurs vides sont
//     complétées, les avis manquants ajoutés, et les prêts seulement s'il n'en
//     a encore aucun.

const crypto = require("crypto");

const FRANCAIS = {locale: "fr", strength: 2};      // casse ignorée, accents comptés
const JOUR_MS = 24 * 3600 * 1000;
const CHAMPS_FILM = ["titre", "titre_original", "annee", "realisateur", "duree_min", "synopsis",
                     "support", "format", "emplacement", "affiche_url", "bande_annonce_url",
                     "wikipedia_url"];

// Minuscules, sans accents (é → e, œ → oe) : même règle que normaliser() dans
// app/films.py de l'API, qui cherche dans ce champ.
function normaliser(texte) {
  return texte.toLowerCase().normalize("NFKD").replace(/\p{M}/gu, "")
    .replace(/œ/g, "oe").replace(/æ/g, "ae").replace(/ß/g, "ss");
}

function clesRecherche(film) {
  return [film.titre, film.titre_original, film.realisateur].filter(Boolean).map(normaliser);
}

function prochainId(base, compteur) {
  return base.compteurs.findOneAndUpdate(
    {_id: compteur}, {$inc: {seq: 1}}, {upsert: true, returnDocument: "after"}).seq;
}

function chargerDemo(base, fichier) {
  const contenu = require("fs").readFileSync(fichier);
  const version = "demo-" + crypto.createHash("sha256").update(contenu).digest("hex").slice(0, 12);
  if (base.migrations.findOne({_id: version})) {
    print("Données de démonstration déjà chargées.");
    return;
  }
  const demo = JSON.parse(contenu);

  // Les dates du fichier sont relatives : « il y a N jours ». Les dates de prêt
  // sont des jours entiers (minuit UTC).
  const maintenant = new Date();
  const ilYA = jours => new Date(maintenant.getTime() - jours * JOUR_MS);
  const minuit = Date.UTC(maintenant.getUTCFullYear(), maintenant.getUTCMonth(), maintenant.getUTCDate());
  const jourIlYA = jours => (jours === null ? null : new Date(minuit - jours * JOUR_MS));

  const membres = {};
  for (const m of demo.membres) {
    let compte = base.utilisateurs.findOne({email: m.email});
    if (!compte) {
      compte = {
        _id: prochainId(base, "utilisateurs"), nom: m.nom, email: m.email,
        mot_de_passe: "!", role: "membre", actif: false, version_jeton: 0,   // « ! » : aucun mot de passe
        derniere_connexion: ilYA(m.connecte_il_y_a_jours), date_creation: ilYA(m.inscrit_il_y_a_jours),
      };
      base.utilisateurs.insertOne(compte);
    }
    membres[m.email] = compte._id;
  }

  // Nom de chaque genre tel qu'il est écrit dans la base (« science-fiction »
  // peut déjà y exister sous la forme « Science-fiction »).
  const genres = {};
  for (const nom of demo.genres) {
    let genre = base.genres.find({nom}).collation(FRANCAIS).limit(1).toArray()[0];
    if (!genre) {
      genre = {_id: prochainId(base, "genres"), nom};
      base.genres.insertOne(genre);
    }
    genres[nom.toLowerCase()] = genre.nom;
  }

  let ajoutes = 0;
  let completes = 0;
  for (const f of demo.films) {
    const avis = f.avis.filter(a => a.membre in membres).map(a => ({
      utilisateur_id: membres[a.membre], note: a.note, commentaire: a.commentaire,
      date_avis: ilYA(a.il_y_a_jours),
    }));
    const nomsGenres = f.genres.map(nom => genres[nom.toLowerCase()]);
    const film = base.films.findOne({titre: f.titre, annee: f.annee});
    if (!film) {
      const nouveau = {_id: prochainId(base, "films")};
      for (const champ of CHAMPS_FILM) {
        nouveau[champ] = f[champ];
      }
      Object.assign(nouveau, {
        genres: nomsGenres, ajoute_par: membres[f.ajoute_par] ?? null,
        date_ajout: ilYA(f.ajoute_il_y_a_jours), avis, prets: [], recherche: clesRecherche(f),
      });
      base.films.insertOne(nouveau);
      ajoutes++;
      continue;
    }
    const complements = {};
    for (const champ of CHAMPS_FILM) {
      if (film[champ] === null && f[champ] !== null) {
        complements[champ] = f[champ];
      }
    }
    if (film.genres.length === 0 && nomsGenres.length > 0) {
      complements.genres = nomsGenres;
    }
    const avisManquants = avis.filter(a => !film.avis.some(x => x.utilisateur_id === a.utilisateur_id));
    if (Object.keys(complements).length > 0 || avisManquants.length > 0) {
      base.films.updateOne({_id: film._id}, {
        $set: {...complements, recherche: clesRecherche({...film, ...complements})},
        $push: {avis: {$each: avisManquants}},
      });
      completes++;
    }
  }

  // Prêts : seulement pour les films qui n'en ont encore aucun, du plus ancien
  // au plus récent pour que les identifiants suivent l'ordre chronologique.
  const sansPret = new Set(base.films.find({prets: {$size: 0}}, {_id: 1}).toArray().map(d => d._id));
  const prets = [];
  for (const f of demo.films) {
    const film = base.films.findOne({titre: f.titre, annee: f.annee}, {_id: 1});
    if (sansPret.has(film._id)) {
      prets.push(...f.prets.map(p => ({film_id: film._id, ...p})));
    }
  }
  prets.sort((a, b) => b.prete_il_y_a_jours - a.prete_il_y_a_jours);
  for (const p of prets) {
    base.films.updateOne({_id: p.film_id}, {$push: {prets: {
      _id: prochainId(base, "prets"), emprunteur: p.emprunteur,
      date_pret: jourIlYA(p.prete_il_y_a_jours), date_retour_prevue: jourIlYA(p.retour_prevu_il_y_a_jours),
      date_retour: jourIlYA(p.rendu_il_y_a_jours), commentaire: p.commentaire,
    }}});
  }

  base.migrations.insertOne({_id: version, appliquee_le: new Date()});
  print(`Données de démonstration (${version}) : ${ajoutes} films ajoutés, ${completes} complétés, `
        + `${prets.length} prêts ajoutés.`);
}
