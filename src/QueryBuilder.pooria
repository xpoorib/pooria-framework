# Safe SQLite query builder. Identifiers and operators are validated; all data
# values become SQLite placeholders and are bound by the native driver.
use Collections.
use Strings.
use "Database".

type Query { table as Text, columns as List[Any], conditions as List[Any], orders as List[Any], values as List[Any], limit as Int, offset as Int, has_limit as Bool }
type Condition { column as Text, operator as Text, connector as Text }
type Ordering { column as Text, direction as Text }
type Statement { sql as Text, params as List[Any] }

function identifier_valid(name as Text, allow_star as Bool) as Bool
  let length as Int be Strings.length(name).
  if allow_star and name == "*" then
    return true.
  end
  if length < 1 or length > 128 then
    return false.
  end
  let index as Int be 0.
  while index < length do
    let code as Int be Strings.ord(Strings.slice(name, index, index + 1)).
    let alpha as Bool be (code >= 65 and code <= 90) or (code >= 97 and code <= 122).
    let digit as Bool be code >= 48 and code <= 57.
    if index == 0 then
      if not alpha and code != 95 then
        return false.
      end
    else if not alpha and not digit and code != 95 then
      return false.
    end
    set index to index + 1.
  end
  return true.
end

function quote_identifier(name as Text, allow_star as Bool) as Text
  if not identifier_valid(name, allow_star) then
    raise "QueryBuilder: invalid SQL identifier.".
  end
  if name == "*" then
    return "*".
  end
  return "\"" + name + "\"".
end

function create(table as Text, columns as List[Any]) as Query
  quote_identifier(table, false).
  let checked be [].
  if len(columns) == 0 then
    Collections.push(checked, "*").
  else
    for column_value in columns do
      let column as Text be column_value.
      quote_identifier(column, true).
      Collections.push(checked, column).
    end
  end
  return Query{table: table, columns: checked, conditions: [], orders: [], values: [], limit: 0, offset: 0, has_limit: false}.
end

function select(table as Text) as Query
  return create(table, []).
end

function where(query as Query, column as Text, operator as Text, value as Any) as Query
  return add_condition(query, column, operator, "AND", value).
end

function or_where(query as Query, column as Text, operator as Text, value as Any) as Query
  return add_condition(query, column, operator, "OR", value).
end

function add_condition(query as Query, column as Text, operator as Text, connector as Text, value as Any) as Query
  let allowed as Bool be operator == "=" or operator == "!=" or operator == "<" or operator == "<=" or operator == ">" or operator == ">=" or operator == "LIKE" or operator == "IS" or operator == "IS NOT".
  if not allowed then
    raise "QueryBuilder: unsupported comparison operator.".
  end
  if connector != "AND" and connector != "OR" then
    raise "QueryBuilder: invalid condition connector.".
  end
  quote_identifier(column, false).
  Collections.push(query.conditions, Condition{column: column, operator: operator, connector: connector}).
  Collections.push(query.values, value).
  return query.
end

function valid_operator(operator as Text) as Bool
  return operator == "=" or operator == "!=" or operator == "<" or operator == "<=" or operator == ">" or operator == ">=" or operator == "LIKE" or operator == "IS" or operator == "IS NOT".
end

function condition_sql(condition as Condition) as Text
  if not valid_operator(condition.operator) or (condition.connector != "AND" and condition.connector != "OR") then
    raise "QueryBuilder: invalid condition operator or connector.".
  end
  return quote_identifier(condition.column, false) + " " + condition.operator + " ?".
end

function order_by(query as Query, column as Text, direction as Text) as Query
  let upper as Text be Strings.upper(direction).
  if upper != "ASC" and upper != "DESC" then
    raise "QueryBuilder: direction must be ASC or DESC.".
  end
  quote_identifier(column, false).
  Collections.push(query.orders, Ordering{column: column, direction: upper}).
  return query.
end

function limit(query as Query, count as Int) as Query
  if count < 0 then
    raise "QueryBuilder: limit must be non-negative.".
  end
  set query.limit to count.
  set query.has_limit to true.
  return query.
end

function offset(query as Query, count as Int) as Query
  if count < 0 then
    raise "QueryBuilder: offset must be non-negative.".
  end
  set query.offset to count.
  return query.
end

function select_statement(query as Query) as Statement
  let sql as Text be "SELECT ".
  let i as Int be 0.
  for column in query.columns do
    if i > 0 then
      set sql to sql + ", ".
    end
    set sql to sql + quote_identifier(to_text(column), true).
    set i to i + 1.
  end
  set sql to sql + " FROM " + quote_identifier(query.table, false).
  if len(query.conditions) > 0 then
    set sql to sql + " WHERE ".
    let position as Int be 0.
    for item in query.conditions do
      let condition as Condition be item.
      if position > 0 then
        if condition.connector != "AND" and condition.connector != "OR" then
          raise "QueryBuilder: invalid condition connector.".
        end
        set sql to sql + " " + condition.connector + " ".
      end
      set sql to sql + condition_sql(condition).
      set position to position + 1.
    end
  end
  if len(query.orders) > 0 then
    set sql to sql + " ORDER BY ".
    let position as Int be 0.
    for item in query.orders do
      let ordering as Ordering be item.
      if position > 0 then
        set sql to sql + ", ".
      end
      if ordering.direction != "ASC" and ordering.direction != "DESC" then
        raise "QueryBuilder: invalid sort direction.".
      end
      set sql to sql + quote_identifier(ordering.column, false) + " " + ordering.direction.
      set position to position + 1.
    end
  end
  let params as List[Any] be [].
  for value in query.values do
    Collections.push(params, value).
  end
  if query.has_limit then
    set sql to sql + " LIMIT ?".
    Collections.push(params, query.limit).
    if query.offset > 0 then
      set sql to sql + " OFFSET ?".
      Collections.push(params, query.offset).
    end
  else if query.offset > 0 then
    set sql to sql + " LIMIT -1 OFFSET ?".
    Collections.push(params, query.offset).
  end
  return Statement{sql: sql, params: params}.
end

function all(connection as Connection, query as Query) as List[Any]
  let statement as Statement be select_statement(query).
  return Database.query(connection, statement.sql, statement.params).
end

function first(connection as Connection, query as Query) as Any
  limit(query, 1).
  let rows be all(connection, query).
  if len(rows) == 0 then
    return nil.
  end
  return rows[0].
end

function insert(connection as Connection, table as Text, data as Map[Text, Any]) as Execution
  let safe_table as Text be quote_identifier(table, false).
  let keys be Collections.keys(data).
  if len(keys) == 0 then
    return Database.execute(connection, "INSERT INTO " + safe_table + " DEFAULT VALUES", []).
  end
  let sql as Text be "INSERT INTO " + safe_table + " (".
  let values_sql as Text be " VALUES (".
  let params as List[Any] be [].
  let position as Int be 0.
  for key_value in keys do
    let key as Text be key_value.
    if position > 0 then
      set sql to sql + ", ".
      set values_sql to values_sql + ", ".
    end
    set sql to sql + quote_identifier(key, false).
    set values_sql to values_sql + "?".
    Collections.push(params, data[key]).
    set position to position + 1.
  end
  set sql to sql + ")" + values_sql + ")".
  return Database.execute(connection, sql, params).
end

function update(connection as Connection, table as Text, data as Map[Text, Any], query as Query) as Execution
  let safe_table as Text be quote_identifier(table, false).
  let keys be Collections.keys(data).
  if len(keys) == 0 then
    raise "QueryBuilder.update: data must contain at least one column.".
  end
  let sql as Text be "UPDATE " + safe_table + " SET ".
  let params as List[Any] be [].
  let position as Int be 0.
  for key_value in keys do
    let key as Text be key_value.
    if position > 0 then
      set sql to sql + ", ".
    end
    set sql to sql + quote_identifier(key, false) + " = ?".
    Collections.push(params, data[key]).
    set position to position + 1.
  end
  if len(query.conditions) > 0 then
    set sql to sql + " WHERE ".
    set position to 0.
    for condition_value in query.conditions do
      let condition as Condition be condition_value.
      if position > 0 then
        if condition.connector != "AND" and condition.connector != "OR" then
          raise "QueryBuilder: invalid condition connector.".
        end
        set sql to sql + " " + condition.connector + " ".
      end
      set sql to sql + condition_sql(condition).
      set position to position + 1.
    end
  end
  for value in query.values do
    Collections.push(params, value).
  end
  return Database.execute(connection, sql, params).
end

function delete(connection as Connection, table as Text, query as Query) as Execution
  let sql as Text be "DELETE FROM " + quote_identifier(table, false).
  if len(query.conditions) > 0 then
    set sql to sql + " WHERE ".
    let position as Int be 0.
    for condition_value in query.conditions do
      let condition as Condition be condition_value.
      if position > 0 then
        if condition.connector != "AND" and condition.connector != "OR" then
          raise "QueryBuilder: invalid condition connector.".
        end
        set sql to sql + " " + condition.connector + " ".
      end
      set sql to sql + condition_sql(condition).
      set position to position + 1.
    end
  end
  let params as List[Any] be [].
  for value in query.values do
    Collections.push(params, value).
  end
  return Database.execute(connection, sql, params).
end
