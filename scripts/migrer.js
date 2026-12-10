// Met la base MongoDB au niveau de ce dépôt, sans rien effacer.
//
// Exécuté par la commande « migrer » de l'image (scripts/migrer.sh) à chaque
// démarrage de l'application, après MongoDB et avant l'API, avec le compte
// d'administration de MongoDB :
//   1. chaque collection décrite dans schema/ est créée ou mise à jour :
//      validateur JSON Schema et index ;
//   2. le rôle et le compte de l'API reçoivent exactement les droits listés
//      dans ces fichiers (« droits_api »), rien de plus ;
//   3. si DONNEES_DEMO=1, les données de démonstration manquantes sont
//      ajoutées quand leur version change (voir demo.js).
//
// Variables d'environnement :
//   HOTE_BASE                              serveur MongoDB (db par défaut)
//   BASE                                   base de l'application (videotheque par défaut)
//   MONGO_ROOT_USER, MONGO_ROOT_PASSWORD   compte d'administration de MongoDB
//   API_DB_PASSWORD                        mot de passe du compte de l'API
//   DONNEES_DEMO                           1 : charge la démonstration
// Les mots de passe sont lus dans l'environnement, jamais passés en argument
// d'une commande (ils seraient visibles dans la liste des processus).

const fs = require("fs");
const path = require("path");

const RACINE = path.join(__dirname, "..");
const COMPTE_API = "videotheque_api";

function variable(nom, defaut) {
  const valeur = process.env[nom] || defaut;
  if (!valeur) {
    throw new Error(`La variable ${nom} doit être définie.`);
  }
  return valeur;
}

// Au premier lancement, MongoDB crée le compte d'administration avant d'accepter
// les connexions du réseau : on patiente jusqu'à une minute.
function connecter() {
  const uri = `mongodb://${variable("HOTE_BASE", "db")}:27017/?serverSelectionTimeoutMS=2000`;
  let connexion;
  for (let essai = 1; ; essai++) {
    try {
      connexion = new Mongo(uri);
      connexion.getDB("admin").runCommand({ping: 1});
      break;
    } catch (e) {
      if (essai >= 60) {
        throw new Error(`MongoDB ne répond pas (${e.message}).`);
      }
      sleep(1000);
    }
  }
  try {
    connexion.getDB("admin").auth(variable("MONGO_ROOT_USER"), variable("MONGO_ROOT_PASSWORD"));
  } catch (e) {
    throw new Error("Authentification refusée par MongoDB. Le mot de passe d'administration est "
                    + "fixé à la création du volume : il doit être celui de MONGO_ROOT_PASSWORD "
                    + "à ce moment-là.");
  }
  return connexion;
}

function lireSchemas() {
  const dossier = path.join(RACINE, "schema");
  return fs.readdirSync(dossier).filter(f => f.endsWith(".json")).sort()
    .map(f => JSON.parse(fs.readFileSync(path.join(dossier, f), "utf8")));
}

// Crée la collection ou met à jour son validateur, puis aligne ses index sur
// le fichier : les index absents sont créés, ceux qui ont changé reconstruits,
// ceux qui ne sont plus décrits supprimés.
function appliquerCollection(base, schema) {
  const options = {validator: schema.validateur, validationLevel: "strict", validationAction: "error"};
  if (base.getCollectionNames().includes(schema.collection)) {
    base.runCommand({collMod: schema.collection, ...options});
  } else {
    base.createCollection(schema.collection, options);
    print(`  collection créée : ${schema.collection}`);
  }
  const collection = base.getCollection(schema.collection);
  const voulus = schema.index.map(index => index.options.name);
  for (const index of collection.getIndexes()) {
    if (index.name !== "_id_" && !voulus.includes(index.name)) {
      collection.dropIndex(index.name);
      print(`  index supprimé : ${schema.collection}.${index.name}`);
    }
  }
  for (const {cle, options: optionsIndex} of schema.index) {
    try {
      collection.createIndex(cle, optionsIndex);
    } catch (e) {
      if (e.codeName !== "IndexOptionsConflict" && e.codeName !== "IndexKeySpecsConflict") {
        throw e;
      }
      collection.dropIndex(optionsIndex.name);
      collection.createIndex(cle, optionsIndex);
      print(`  index reconstruit : ${schema.collection}.${optionsIndex.name}`);
    }
  }
}

// Le compte de l'API ne reçoit que les actions listées pour chaque collection :
// ni création ni suppression de collection ou d'index, ni contournement du
// validateur, aucun accès aux autres bases.
function appliquerDroits(base, schemas) {
  const privileges = schemas.filter(schema => schema.droits_api.length > 0).map(schema => ({
    resource: {db: base.getName(), collection: schema.collection},
    actions: schema.droits_api,
  }));
  if (base.getRole(COMPTE_API)) {
    base.updateRole(COMPTE_API, {privileges, roles: []});
  } else {
    base.createRole({role: COMPTE_API, privileges, roles: []});
  }
  const compte = {
    pwd: variable("API_DB_PASSWORD"),
    roles: [{role: COMPTE_API, db: base.getName()}],
    mechanisms: ["SCRAM-SHA-256"],
  };
  if (base.getUser(COMPTE_API)) {
    base.updateUser(COMPTE_API, compte);
  } else {
    base.createUser({user: COMPTE_API, ...compte});
  }
}

const base = connecter().getDB(variable("BASE", "videotheque"));
const schemas = lireSchemas();
for (const schema of schemas) {
  appliquerCollection(base, schema);
}
print(`Schéma appliqué à la base ${base.getName()} : ${schemas.length} collections.`);
appliquerDroits(base, schemas);
print(`Droits du compte ${COMPTE_API} à jour.`);

if (process.env.DONNEES_DEMO === "1") {
  load(path.join(__dirname, "demo.js"));
  chargerDemo(base, path.join(RACINE, "demo", "videotheque_demo.json"));
}
print("Base à jour.");
