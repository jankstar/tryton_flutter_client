import 'form_harness.dart';

/// A party-like model on the fake server for the tests of the control
/// sizes: form with char, many2one, date, numeric, boolean, selection, a
/// notebook (page icon) with the one2many `addresses`, a button; list
/// with a link column, a boolean and a button column.
FakeFormRpc controlsServer() => FakeFormRpc({
  'model.test.party.fields_view_get': (p) => p[1] == 'tree'
      ? {
          'type': 'tree',
          'view_id': 3,
          'arch':
              '<tree><field name="name"/><field name="code"/>'
              '<field name="lang"/><field name="amount"/>'
              '<field name="active"/>'
              '<button name="check" string="Check" icon="tryton-ok"/>'
              '</tree>',
          'fields': _fields,
        }
      : {
          ...formView(
            '<form>'
            '<label name="name"/><field name="name"/>'
            '<label name="code"/><field name="code"/>'
            '<label name="lang"/><field name="lang"/>'
            '<label name="birth"/><field name="birth"/>'
            '<label name="amount"/><field name="amount"/>'
            '<label name="active"/><field name="active"/>'
            '<label name="kind"/><field name="kind"/>'
            '<notebook colspan="4">'
            '<page string="Addresses" id="addresses" icon="tryton-attach">'
            '<field name="addresses" colspan="4"/>'
            '</page>'
            '<page string="Other" id="other">'
            '<label name="note"/><field name="note"/>'
            '</page>'
            '</notebook>'
            '<button name="check" string="Check" icon="tryton-ok"/>'
            '</form>',
            _fields,
          ),
          'view_id': 4,
        },
  'model.test.party.search': (_) => [1, 2, 3],
  'model.test.party.search_count': (_) => 3,
  'model.test.party.read': (p) => [
    for (final id in p[0] as List)
      {
        'id': id,
        '_timestamp': '1',
        'name': 'Party $id',
        'code': 'P00$id',
        'lang': 1,
        'lang.': {'rec_name': 'English'},
        'birth': {'__class__': 'date', 'year': 1990, 'month': 5, 'day': id},
        'amount': {'__class__': 'Decimal', 'decimal': '12$id.50'},
        'active': id != 2,
        'kind': 'person',
        'note': 'Note $id',
        'addresses': [11, 12],
      },
  ],
  'model.test.party.view_toolbar_get': (_) => <String, dynamic>{},
  'model.test.party.resources': (_) => <String, dynamic>{},
  'model.test.address.fields_view_get': (p) => p[1] == 'tree'
      ? {
          'type': 'tree',
          'view_id': 5,
          'arch':
              '<tree><field name="street"/><field name="city"/>'
              '<field name="country"/><field name="invoice"/></tree>',
          'fields': _addressFields,
        }
      : {
          ...formView(
            '<form><field name="street"/><field name="city"/>'
            '<field name="country"/><field name="invoice"/></form>',
            _addressFields,
          ),
          'view_id': 6,
        },
  'model.test.address.read': (p) => [
    for (final id in p[0] as List)
      {
        'id': id,
        '_timestamp': '1',
        'street': 'Street $id',
        'city': 'City $id',
        'country': 7,
        'country.': {'rec_name': 'Germany'},
        'invoice': id == 11,
      },
  ],
  'model.test.address.view_toolbar_get': (_) => <String, dynamic>{},
  'model.ir.model.search_read': (_) => <dynamic>[],
  'model.ir.model.get_notification': (_) => <String, dynamic>{},
});

const _fields = {
  'name': {'type': 'char', 'string': 'Name'},
  'code': {'type': 'char', 'string': 'Code', 'size': 12},
  'lang': {'type': 'many2one', 'string': 'Language', 'relation': 'ir.lang'},
  'birth': {'type': 'date', 'string': 'Birth'},
  'amount': {'type': 'numeric', 'string': 'Amount', 'digits': '[16, 2]'},
  'active': {'type': 'boolean', 'string': 'Active'},
  'kind': {
    'type': 'selection',
    'string': 'Kind',
    'selection': [
      ['person', 'Person'],
      ['company', 'Company'],
    ],
  },
  'note': {'type': 'text', 'string': 'Note'},
  'addresses': {
    'type': 'one2many',
    'string': 'Addresses',
    'relation': 'test.address',
    'relation_field': 'party',
  },
};

const _addressFields = {
  'street': {'type': 'char', 'string': 'Street'},
  'city': {'type': 'char', 'string': 'City'},
  'country': {
    'type': 'many2one',
    'string': 'Country',
    'relation': 'test.country',
  },
  'invoice': {'type': 'boolean', 'string': 'Invoice'},
};
