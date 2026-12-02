// Return high-level information on proteins in UNIPROTKB.
// Used by the proteins-info endpoint.

// Case-insensitive typehead search on
 // 1. id
 // 2. entry name
 // 3. recommended name
 // 4. synonyms
 WITH $starts_with_clause AS starts_with_clause,
  // Filter on organism
 $organism_filter AS organism_filter

CALL
{
// Protein identifiers
OPTIONAL MATCH (pProtein:Concept)-[:CODE]->
  (cProtein:Code)-[r]->
  (tProtein:Term)
  WHERE r.CUI=pProtein.CUI
  AND type(r) IN ['PT','SY']
  AND cProtein.SAB='UNIPROTKB'
RETURN cProtein.CODE as id,
       CASE type(r)
         WHEN 'PT' THEN 'recommended_name'
         WHEN 'SY' THEN
          CASE WHEN tProtein.name ENDS WITH '_HUMAN' OR tProtein.name ENDS WITH '_MOUSE'
          THEN 'entry_name'
            ELSE 'synonym'
            END
         ELSE 'synonym'
         END AS ret_key,tProtein.name AS ret_value
ORDER BY id, ret_key
}
//Pivot results
WITH starts_with_clause,organism_filter,id, ret_key, COLLECT(ret_value) AS values
WITH starts_with_clause,organism_filter,id,apoc.map.fromLists(COLLECT(ret_key),COLLECT(values)) AS map
WHERE id IS NOT NULL
 // Allow for typeahead searches. neo4j_logic will replace $starts_with_clause with a parameterized STARTS WITH clause.
 AND CASE
       WHEN starts_with_clause = '' THEN 1=1
       ELSE toLower(id) STARTS WITH toLower(starts_with_clause)
       OR toLower(map["entry_name"][0]) STARTS WITH toLower(starts_with_clause)
       OR toLower(map["recommended_name"][0]) STARTS WITH toLower(starts_with_clause)
       OR ANY (n in map["synonyms"] WHERE n.name STARTS WITH starts_with_clause)
       END

//$organism_filter
 AND CASE
  WHEN organism_filter='all' THEN 1=1
  ELSE map["entry_name"][0] CONTAINS toUpper(organism_filter)
 END

RETURN id,
map['recommended_name'] AS recommended_name,
map['entry_name'] AS entry_name,
map['synonym'] AS synonyms

ORDER BY id
// Pagination parameters to be added by calling function.
SKIP $skiprows
LIMIT $limitrows
